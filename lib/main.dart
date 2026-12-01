import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/firebase_runtime.dart';
import 'services/paper_plane_api.dart';
import 'services/paper_plane_auth.dart';
import 'services/paper_plane_notifications.dart';
import 'services/paper_plane_analytics.dart';
import 'services/paper_plane_localization.dart';
import 'screens/account_screen.dart';
import 'screens/pilot_profile_setup_screen.dart';
import 'screens/first_flight_workshop_screen.dart';
import 'screens/support_screen.dart';
import 'screens/chat_hub_screen.dart';
import 'screens/quiz_screen.dart';
import 'widgets/report_dialog.dart';
import 'widgets/pilot_avatar.dart';

const Color ppNavy = Color(0xFF040A18);
const Color ppNavyDeep = Color(0xFF020611);
const Color ppBlue = Color(0xFF155ECB);
const Color ppBlueLight = Color(0xFF57D6FF);
const Color ppGold = Color(0xFF42D9FF);
const Color ppGoldBright = Color(0xFFB8F1FF);
const Color ppPaper = Color(0xFFF4FAFF);
const Color ppInk = Color(0xFF0C1730);
const Color ppPanel = Color(0xDD0E203B);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Paint the Flutter UI immediately. Firebase and notification plugins must
  // never hold the native launch screen open while awaiting platform channels.
  runApp(const PaperPlaneApp());
}

class PaperPlaneApp extends StatefulWidget {
  const PaperPlaneApp({super.key});

  @override
  State<PaperPlaneApp> createState() => _PaperPlaneAppState();
}

class _PaperPlaneAppState extends State<PaperPlaneApp> {
  bool _firebaseReady = false;

  @override
  void initState() {
    super.initState();
    _initializePlatformServices();
  }

  Future<void> _initializePlatformServices() async {
    try {
      await FirebaseRuntime.initialize().timeout(const Duration(seconds: 15));
    } catch (error) {
      debugPrint('Paper Plane: Firebase startup timed out or failed: $error');
    }

    if (!mounted) return;
    final ready = FirebaseRuntime.isInitialized;
    if (ready) setState(() => _firebaseReady = true);
    if (!ready) return;

    // These are optional enhancements. The app remains usable when notification
    // permissions, FCM, or Analytics are slow or temporarily unavailable.
    unawaited(_initializeNotificationsSafely());
    unawaited(_initializeAnalyticsSafely());
  }

  Future<void> _initializeNotificationsSafely() async {
    try {
      await PaperPlaneNotifications.initializeMessageHandlers()
          .timeout(const Duration(seconds: 8));
    } catch (error) {
      debugPrint('Paper Plane: notification handlers unavailable at startup: $error');
    }

    // Create the Android channel before requesting the system permission.
    await PaperPlaneNotifications.requestSystemPermissionAtLaunch();
  }

  Future<void> _initializeAnalyticsSafely() async {
    try {
      await PaperPlaneAnalytics.initialize().timeout(const Duration(seconds: 8));
    } catch (error) {
      debugPrint('Paper Plane: Analytics startup skipped: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: PaperPlaneLocale.current,
      builder: (context, locale, _) => MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('pt'), Locale('en'), Locale('es'), Locale('fr'), Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scaffoldMessengerKey: PaperPlaneNotifications.scaffoldMessengerKey,
      title: 'Paper Plane',
      debugShowCheckedModeBanner: false,
      navigatorObservers: [
        if (_firebaseReady)
          FirebaseAnalyticsObserver(
            analytics: FirebaseAnalytics.instance,
            nameExtractor: (settings) => settings.name ?? 'PaperPlaneScreen',
          ),
      ],
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: ppNavy,
        colorScheme: ColorScheme.fromSeed(
          seedColor: ppGold,
          brightness: Brightness.dark,
        ).copyWith(
          primary: ppGold,
          secondary: ppBlueLight,
          surface: ppNavy,
        ),
        textTheme: const TextTheme(
          headlineLarge: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.7),
          headlineMedium: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
          titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          bodyLarge: TextStyle(fontSize: 16, height: 1.45),
          bodyMedium: TextStyle(fontSize: 14, height: 1.4),
        ),
      ),
      home: const LaunchRouter(),
    ),
    );
  }
}

void ppPush(BuildContext context, Widget page) {
  Navigator.of(context).push(
    PageRouteBuilder(
      settings: RouteSettings(name: page.runtimeType.toString()),
      pageBuilder: (_, animation, secondaryAnimation) => page,
      transitionsBuilder: (_, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0.035, 0), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 420),
    ),
  );
}

class SpaceBackground extends StatelessWidget {
  const SpaceBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF08172E), Color(0xFF081329), Color(0xFF040A15)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: StarFieldPainter())),
          Positioned(
            top: -115,
            right: -110,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ppBlue.withOpacity(0.10),
                boxShadow: [BoxShadow(color: ppBlue.withOpacity(0.15), blurRadius: 100, spreadRadius: 30)],
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class StarFieldPainter extends CustomPainter {
  const StarFieldPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(21);
    for (var i = 0; i < 125; i++) {
      final dx = random.nextDouble() * size.width;
      final dy = random.nextDouble() * size.height;
      final radius = random.nextDouble() * 1.15 + 0.2;
      final opacity = random.nextDouble() * 0.47 + 0.12;
      final color = i % 11 == 0 ? ppGoldBright : Colors.white;
      canvas.drawCircle(Offset(dx, dy), radius, Paint()..color = color.withOpacity(opacity));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class PlanePainter extends CustomPainter {
  const PlanePainter({this.color = ppGoldBright, this.glow = true, this.fill = true});
  final Color color;
  final bool glow;
  final bool fill;

  @override
  void paint(Canvas canvas, Size size) {
    final nose = Offset(size.width * 0.95, size.height * 0.05);
    final tail = Offset(size.width * 0.30, size.height * 0.53);
    final center = Offset(size.width * 0.43, size.height * 0.63);
    final leftTip = Offset(size.width * 0.05, size.height * 0.42);
    final rightTip = Offset(size.width * 0.61, size.height * 0.95);
    final foldedTail = Offset(size.width * 0.27, size.height * 0.81);

    final plane = Path()
      ..moveTo(leftTip.dx, leftTip.dy)
      ..lineTo(nose.dx, nose.dy)
      ..lineTo(rightTip.dx, rightTip.dy)
      ..lineTo(center.dx, center.dy)
      ..lineTo(foldedTail.dx, foldedTail.dy)
      ..lineTo(tail.dx, tail.dy)
      ..close();
    final leftFacet = Path()
      ..moveTo(leftTip.dx, leftTip.dy)
      ..lineTo(nose.dx, nose.dy)
      ..lineTo(center.dx, center.dy)
      ..close();
    final rightFacet = Path()
      ..moveTo(nose.dx, nose.dy)
      ..lineTo(rightTip.dx, rightTip.dy)
      ..lineTo(center.dx, center.dy)
      ..close();
    final lowerFacet = Path()
      ..moveTo(tail.dx, tail.dy)
      ..lineTo(center.dx, center.dy)
      ..lineTo(rightTip.dx, rightTip.dy)
      ..close();
    final fold = Path()
      ..moveTo(tail.dx, tail.dy)
      ..lineTo(nose.dx, nose.dy)
      ..lineTo(center.dx, center.dy);

    if (glow) {
      canvas.drawPath(
        plane,
        Paint()
          ..color = color.withOpacity(0.32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
    }
    if (fill) {
      final bounds = plane.getBounds();
      canvas.drawPath(
        plane,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFFFF), Color(0xFFF4EFE4), Color(0xFFD7D0C4)],
          ).createShader(bounds),
      );
      canvas.drawPath(leftFacet, Paint()..color = const Color(0xFFC9E2EE).withOpacity(0.54));
      canvas.drawPath(rightFacet, Paint()..color = const Color(0xFFFFE1A3).withOpacity(0.36));
      canvas.drawPath(lowerFacet, Paint()..color = const Color(0xFF8FA8BB).withOpacity(0.24));
    }
    canvas.drawPath(
      plane,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      fold,
      Paint()
        ..color = const Color(0xFF9B8A6D).withOpacity(0.95)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25,
    );
    canvas.drawCircle(nose, 1.8, Paint()..color = Colors.white.withOpacity(0.95));
  }

  @override
  bool shouldRepaint(covariant PlanePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.glow != glow || oldDelegate.fill != fill;
}

class PlaneMark extends StatelessWidget {
  const PlaneMark({super.key, this.width = 112, this.color = ppGoldBright});
  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: width * 0.68,
        child: CustomPaint(painter: PlanePainter(color: color)),
      );
}


class AnimatedPlane extends StatefulWidget {
  const AnimatedPlane({super.key, this.width = 112, this.color = ppGoldBright});
  final double width;
  final Color color;

  @override
  State<AnimatedPlane> createState() => _AnimatedPlaneState();
}

class _AnimatedPlaneState extends State<AnimatedPlane> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2300),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final phase = _controller.value * math.pi * 2;
        return SizedBox(
          width: widget.width,
          height: widget.width * 0.78,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: PlaneTrailPainter(color: widget.color, phase: _controller.value),
                ),
              ),
              Transform.translate(
                offset: Offset(math.sin(phase) * 3.5, -math.cos(phase * 0.8) * 5.5),
                child: Transform.rotate(
                  angle: math.sin(phase) * 0.025,
                  child: PlaneMark(width: widget.width * 0.82, color: widget.color),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class PlaneTrailPainter extends CustomPainter {
  const PlaneTrailPainter({required this.color, required this.phase});
  final Color color;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.08, size.height * 0.87)
      ..cubicTo(
        size.width * 0.28,
        size.height * 0.78,
        size.width * 0.28,
        size.height * 0.40,
        size.width * 0.58,
        size.height * 0.28,
      );
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withOpacity(0.34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    for (var i = 0; i < 19; i++) {
      final t = i / 19;
      final x = size.width * (0.09 + t * 0.49);
      final y = size.height * (0.86 - 0.58 * t + 0.08 * math.sin(t * math.pi * 2 + phase));
      final radius = 0.7 + (1 - t) * 1.1;
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = color.withOpacity((1 - t) * 0.55),
      );
    }
  }

  @override
  bool shouldRepaint(covariant PlaneTrailPainter oldDelegate) => oldDelegate.phase != phase || oldDelegate.color != color;
}

class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 22,
    this.highlight = false,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool highlight;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: color ?? ppPanel,
        border: Border.all(
          color: highlight ? ppGold.withOpacity(0.58) : Colors.white.withOpacity(0.13),
        ),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.22), blurRadius: 18, offset: const Offset(0, 8)),
          if (highlight) BoxShadow(color: ppGold.withOpacity(0.11), blurRadius: 18, spreadRadius: 1),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        child: child,
      ),
    );
  }
}

class GoldButton extends StatelessWidget {
  const GoldButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 58,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF22D8FF), Color(0xFF1677F8), Color(0xFF843CF4)],
        ),
        boxShadow: [
          BoxShadow(color: ppBlueLight.withOpacity(0.22), blurRadius: 19, offset: const Offset(0, 6)),
          BoxShadow(color: const Color(0xFF843CF4).withOpacity(0.16), blurRadius: 24, offset: const Offset(0, 8)),
        ],
      ),
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.white12,
          disabledForegroundColor: Colors.white38,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
          elevation: 0,
          shadowColor: Colors.transparent,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 21), const SizedBox(width: 10)],
            PlaneText(label),
          ],
        ),
      ),
    );
  }
}

class SoftButton extends StatelessWidget {
  const SoftButton({super.key, required this.label, required this.onPressed, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon ?? Icons.arrow_forward_rounded, size: 19),
        label: PlaneText(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: ppGoldBright,
          side: BorderSide(color: ppGold.withOpacity(0.48)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12, top: 18),
        child: Row(
          children: [
            Expanded(child: PlaneText(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

class ScreenFrame extends StatelessWidget {
  const ScreenFrame({super.key, required this.title, required this.child, this.action});
  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ppNavy,
      body: SpaceBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xE51A3B65), Color(0xCC091A34)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: ppBlueLight.withOpacity(0.22)),
                    boxShadow: [
                      BoxShadow(
                        color: ppBlue.withOpacity(0.13),
                        blurRadius: 20,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: PaperPlaneLocale.translate('Voltar'),
                        onPressed: () => Navigator.maybePop(context),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: ppBlueLight, size: 19),
                      ),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) => FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.12),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          ),
                          child: PlaneText(
                            title,
                            key: ValueKey<String>(title),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 44, child: action ?? const SizedBox.shrink()),
                    ],
                  ),
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

void _replaceWithMain(NavigatorState navigator, String? firstFlightId) {
  navigator.pushReplacement(
    PageRouteBuilder(
      settings: const RouteSettings(name: 'MainShell'),
      pageBuilder: (_, __, ___) => MainShell(initialFlightId: firstFlightId),
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
      transitionDuration: const Duration(milliseconds: 650),
    ),
  );
}

class LaunchRouter extends StatefulWidget {
  const LaunchRouter({super.key});
  @override
  State<LaunchRouter> createState() => _LaunchRouterState();
}

class _LaunchRouterState extends State<LaunchRouter> {
  late Future<Widget> _destination;

  @override
  void initState() {
    super.initState();
    _destination = _resolveDestination();
  }

  Future<Widget> _resolveDestination() async {
    try {
      await FirebaseRuntime.initialize().timeout(const Duration(seconds: 15));
    } catch (error) {
      debugPrint('Paper Plane: launch initialization did not complete: $error');
      return const SplashScreen();
    }
    if (!FirebaseRuntime.isInitialized) return const SplashScreen();

    User? user;
    try {
      user = await FirebaseAuth.instance
          .authStateChanges()
          .first
          .timeout(const Duration(seconds: 8));
    } catch (error) {
      debugPrint('Paper Plane: could not restore Firebase session: $error');
      return const SplashScreen();
    }
    if (user == null || user.isAnonymous) return const SplashScreen();

    try {
      await PaperPlaneApi.instance
          .bootstrapPilot()
          .timeout(const Duration(seconds: 8));
      final profileResult = await PaperPlaneApi.instance
          .getProfile()
          .timeout(const Duration(seconds: 8));
      final pilot = profileResult['pilot'] as Map<String, dynamic>? ?? const {};
      PaperPlaneLocale.setLanguage(
        pilot['preferred_language']?.toString() ?? pilot['language']?.toString(),
      );
      // A completed profile opens Home immediately. The first-flight workshop
      // belongs to registration, never to every app reopening.
      final profileCompleted = pilot['profile_completed'] == 1 ||
          pilot['profile_completed'] == true;
      if (profileCompleted) return const MainShell();
      return AccountScreen(
        onAuthenticated: (firstFlightId) {
          if (!mounted) return;
          _replaceWithMain(Navigator.of(context), firstFlightId);
        },
      );
    } catch (error) {
      // A temporary API/D1/network failure is not a sign-out. Keep an existing
      // Firebase pilot in the app; Home displays the sync error and can retry.
      debugPrint('Paper Plane: profile bootstrap unavailable; opening Home: $error');
      return const MainShell();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: _destination,
      builder: (context, snapshot) {
        if (snapshot.hasData) return snapshot.data!;
        return const Scaffold(
          backgroundColor: ppNavy,
          body: SpaceBackground(
            child: Center(child: CircularProgressIndicator(color: ppGoldBright)),
          ),
        );
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();

  late final Animation<double> _appear = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  late final Animation<double> _rise = Tween<double>(begin: 24, end: 0).animate(
    CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _start() {
    final navigator = Navigator.of(context);
    navigator.pushReplacement(
      PageRouteBuilder(
        settings: const RouteSettings(name: 'AccountEntry'),
        pageBuilder: (_, __, ___) => AccountScreen(
          onAuthenticated: (firstFlightId) => _replaceWithMain(navigator, firstFlightId),
        ),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 650),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SpaceBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => Opacity(
              opacity: _appear.value,
              child: Transform.translate(
                offset: Offset(0, _rise.value),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 18, 28, 34),
                  child: Column(
                    children: [
                      const Spacer(flex: 2),
                      const AnimatedPlane(width: 245, color: Colors.white),
                      const SizedBox(height: 36),
                      const PlaneText(
                        'PAPER PLANE',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 34, letterSpacing: 3.5, fontWeight: FontWeight.w400),
                      ),
                      const SizedBox(height: 12),
                      const PlaneText(
                        'Envia uma mensagem e descobre o mundo.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 17, color: Colors.white70),
                      ),
                      const Spacer(flex: 3),
                      GoldButton(label: 'Começar a voar', icon: Icons.flight_takeoff_rounded, onPressed: _start, height: 66),
                      const SizedBox(height: 18),
                      const PlaneText('Um pensamento. Um avião. O mundo inteiro.', style: TextStyle(color: Colors.white38, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialFlightId});
  final String? initialFlightId;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _index = 0;
  final GlobalKey<_OpenSkyPageState> _openSkyKey = GlobalKey<_OpenSkyPageState>();
  StreamSubscription<User?>? _authSubscription;
  String? _activeUid;
  bool _sessionTransitioning = false;
  Timer? _presenceTimer;


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _activeUid = _signedInUid(FirebaseAuth.instance.currentUser);
    _sendPresenceHeartbeat();
    _presenceTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _sendPresenceHeartbeat();
      }
    });
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
      _handleAuthStateChanged,
      onError: (Object error, StackTrace stack) {
        debugPrint('Paper Plane: account-session listener failed: $error');
      },
    );
    PaperPlaneNotifications.onOpenInbox = _openInboxFromNotification;
    PaperPlaneNotifications.onOpenPlane = _openPlaneFromNotification;
    PaperPlaneNotifications.onOpenSentPlane = _openSentPlaneFromNotification;
    PaperPlaneNotifications.onOpenChat = _openChatFromNotification;
    PaperPlaneNotifications.onOpenOpenSky = _openOpenSkyAfterPublish;
    unawaited(PaperPlaneNotifications.registerDeviceIfAuthorized());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pendingSentAirplaneId = PaperPlaneNotifications.consumePendingSentPlaneOpen();
      final pendingAirplaneId = PaperPlaneNotifications.consumePendingPlaneOpen();
      if (pendingSentAirplaneId != null) {
        _openSentPlaneFromNotification(pendingSentAirplaneId);
      } else if (pendingAirplaneId != null) {
        _openPlaneFromNotification(pendingAirplaneId);
      } else if (PaperPlaneNotifications.consumePendingChatOpen()) {
        _openChatFromNotification();
      } else if (PaperPlaneNotifications.consumePendingInboxOpen()) {
        _openInboxFromNotification();
      }
      final firstFlightId = widget.initialFlightId;
      if (firstFlightId != null && firstFlightId.isNotEmpty) {
        ppPush(context, FlightScreen(airplaneId: firstFlightId));
      }
    });
  }

  String? _signedInUid(User? user) =>
      user == null || user.isAnonymous ? null : user.uid;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sendPresenceHeartbeat();
    }
  }

  Future<void> _sendPresenceHeartbeat() async {
    if (_signedInUid(FirebaseAuth.instance.currentUser) == null) return;
    try {
      await PaperPlaneApi.instance.updatePresence();
    } catch (error) {
      // Presence is best-effort; chat and messaging stay available offline.
      debugPrint('Paper Plane: presence heartbeat skipped: $error');
    }
  }

  void _handleAuthStateChanged(User? user) {
    final nextUid = _signedInUid(user);
    if (nextUid == _activeUid) return;
    _activeUid = nextUid;
    unawaited(_transitionToAccountSession(user, nextUid));
  }

  Future<void> _transitionToAccountSession(User? user, String? uid) async {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    setState(() => _sessionTransitioning = true);

    // Account-scoped UI, media and pending notification destinations must never
    // survive into another Firebase identity.
    PaperPlaneNotifications.onOpenInbox = null;
    PaperPlaneNotifications.onOpenPlane = null;
    PaperPlaneNotifications.onOpenSentPlane = null;
    PaperPlaneNotifications.onOpenChat = null;
    PaperPlaneNotifications.onOpenOpenSky = null;
    PaperPlaneNotifications.resetPendingRoutes();
    PaperPlaneLocale.resetToDeviceLanguage();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();

    Widget destination;
    if (uid == null || user == null) {
      destination = const SplashScreen();
    } else {
      try {
        await PaperPlaneApi.instance
            .bootstrapPilot()
            .timeout(const Duration(seconds: 8));
        final profileResult = await PaperPlaneApi.instance
            .getProfile()
            .timeout(const Duration(seconds: 8));
        if (FirebaseAuth.instance.currentUser?.uid != uid) return;
        final pilot = profileResult['pilot'] as Map<String, dynamic>? ?? const {};
        PaperPlaneLocale.setLanguage(
          pilot['preferred_language']?.toString() ??
              pilot['language']?.toString(),
        );
        final profileCompleted = pilot['profile_completed'] == 1 ||
            pilot['profile_completed'] == true;
        if (profileCompleted) {
          destination = MainShell(key: ValueKey('paper-plane-session-$uid'));
        } else {
          destination = AccountScreen(
            onAuthenticated: (firstFlightId) =>
                _replaceWithMain(navigator, firstFlightId),
          );
        }
      } catch (error) {
        if (FirebaseAuth.instance.currentUser?.uid != uid) return;
        debugPrint('Paper Plane: new account profile could not be loaded yet: $error');
        destination = AccountScreen(
          onAuthenticated: (firstFlightId) =>
              _replaceWithMain(navigator, firstFlightId),
        );
      }
    }

    if (!mounted || _signedInUid(FirebaseAuth.instance.currentUser) != uid) {
      return;
    }
    // Ignore any notification tap that arrived while the old shell was being
    // replaced; the new account must not inherit an old account's destination.
    PaperPlaneNotifications.resetPendingRoutes();
    navigator.pushAndRemoveUntil(
      PageRouteBuilder(
        settings: RouteSettings(name: uid == null ? 'SignedOut' : 'AccountSession:$uid'),
        pageBuilder: (_, animation, secondaryAnimation) => destination,
        transitionsBuilder: (_, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 320),
      ),
      (route) => false,
    );
  }

  void _selectTab(int index) {
    if (mounted) setState(() => _index = index);
  }

  void _openWrite() => ppPush(context, const WritePlaneScreen());

  void _openInboxFromHome() {
    if (!mounted) return;
    _selectTab(3);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ppPush(context, const InboxPage());
    });
  }

  void _openInboxFromNotification() => _openInboxFromHome();

  void _openChatFromNotification() => _selectTab(3);

  void _openOpenSkyAfterPublish() {
    if (!mounted) return;
    _selectTab(1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openSkyKey.currentState?._refresh();
    });
  }

  void _openSentPlaneFromNotification(String airplaneId) {
    if (!mounted || airplaneId.isEmpty) return;
    ppPush(context, FlightScreen(airplaneId: airplaneId));
  }

  Future<void> _openPlaneFromNotification(String airplaneId) async {
    if (!mounted || airplaneId.isEmpty) return;
    _selectTab(3);
    String? senderCountry;
    try {
      final response = await PaperPlaneApi.instance.getInbox();
      final items = (response['items'] as List<dynamic>? ?? const []).whereType<Map>();
      for (final item in items) {
        if (item['id']?.toString() == airplaneId) {
          senderCountry = item['sender_country_code']?.toString();
          break;
        }
      }
    } catch (_) {
      // The inbox remains available if the connection is temporarily unavailable.
    }
    if (!mounted) return;
    ppPush(context, IncomingPlaneScreen(airplaneId: airplaneId, countryCode: senderCountry));
  }

  @override
  void dispose() {
    _presenceTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    PaperPlaneNotifications.onOpenInbox = null;
    PaperPlaneNotifications.onOpenPlane = null;
    PaperPlaneNotifications.onOpenSentPlane = null;
    PaperPlaneNotifications.onOpenChat = null;
    PaperPlaneNotifications.onOpenOpenSky = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_sessionTransitioning) {
      return const Scaffold(
        backgroundColor: ppNavyDeep,
        body: SpaceBackground(
          child: Center(
            child: CircularProgressIndicator(color: ppBlueLight),
          ),
        ),
      );
    }

    final pages = <Widget>[
      HomePage(
        onWrite: _openWrite,
        onOpenInbox: _openInboxFromHome,
        onExplore: () => _selectTab(1),
        onOpenFriends: () => _selectTab(3),
        onOpenMore: () => _selectTab(4),
      ),
      OpenSkyPage(key: _openSkyKey),
      const SizedBox.shrink(),
      ChatHubScreen(onExplore: () => _selectTab(1)),
      const MorePage(),
    ];

    return Scaffold(
      backgroundColor: ppNavyDeep,
      body: SpaceBackground(
        child: SafeArea(child: IndexedStack(index: _index, children: pages)),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: const Color(0xF2051028),
          border: Border(top: BorderSide(color: ppBlueLight.withOpacity(0.20))),
          boxShadow: [
            BoxShadow(color: ppBlue.withOpacity(0.16), blurRadius: 24, offset: const Offset(0, -6)),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 76,
            child: Row(children: [
              _navItem(0, Icons.home_outlined, Icons.home_rounded, 'Início'),
              _navItem(1, Icons.explore_outlined, Icons.explore_rounded, 'Explorar'),
              Expanded(
                child: Center(
                  child: InkWell(
                    onTap: _openWrite,
                    borderRadius: BorderRadius.circular(30),
                    child: Container(
                      height: 58,
                      width: 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF40E0FF), Color(0xFF147BFA), Color(0xFF8538F4)],
                        ),
                        border: Border.all(color: Colors.white.withOpacity(0.42), width: 1.2),
                        boxShadow: [
                          BoxShadow(color: ppBlueLight.withOpacity(0.42), blurRadius: 22, spreadRadius: 1),
                          BoxShadow(color: const Color(0xFF8438F4).withOpacity(0.25), blurRadius: 28, offset: const Offset(0, 7)),
                        ],
                      ),
                      child: const Icon(Icons.send_rounded, color: Colors.white, size: 27),
                    ),
                  ),
                ),
              ),
              _navItem(3, Icons.people_outline_rounded, Icons.people_alt_rounded, 'Amigos'),
              _navItem(4, Icons.grid_view_rounded, Icons.grid_view_rounded, 'Mais'),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon, IconData selectedIcon, String label) {
    final selected = _index == index;
    return Expanded(
      child: InkWell(
        onTap: () => _selectTab(index),
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 1),
          decoration: BoxDecoration(
            color: selected ? ppBlue.withOpacity(0.19) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: selected ? Border.all(color: ppBlueLight.withOpacity(0.18)) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? selectedIcon : icon, color: selected ? ppBlueLight : Colors.white70, size: 21),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: PlaneText(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: selected ? ppBlueLight : Colors.white60,
                    fontSize: 9.5,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.onWrite,
    required this.onOpenInbox,
    required this.onExplore,
    required this.onOpenFriends,
    required this.onOpenMore,
  });

  final VoidCallback onWrite;
  final VoidCallback onOpenInbox;
  final VoidCallback onExplore;
  final VoidCallback onOpenFriends;
  final VoidCallback onOpenMore;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic> _profile = {};
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _sent = [];
  List<Map<String, dynamic>> _atlasRoutes = [];
  bool _atlasLoaded = false;
  int _unread = 0;
  String? _firstFlightState;
  Map<String, dynamic> _firstFlight = {};
  bool _loading = true;
  String? _error;
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    _refresh();
    _syncTimer = Timer.periodic(const Duration(minutes: 2), (_) => _refresh());
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      await PaperPlaneAuth.requireSignedInPilot();
      final includeAtlas = !_atlasLoaded;
      final requests = <Future<Map<String, dynamic>>>[
        PaperPlaneApi.instance.getProfile(),
        PaperPlaneApi.instance.getSentPlanes(),
        PaperPlaneApi.instance.getInbox(),
      ];
      if (includeAtlas) requests.add(PaperPlaneApi.instance.getSkyAtlas());
      final results = await Future.wait(requests);
      final pilot = results[0]['pilot'] as Map<String, dynamic>? ?? {};
      final stats = results[0]['stats'] as Map<String, dynamic>? ?? {};
      final sent = (results[1]['items'] as List<dynamic>? ?? const [])
          .whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      final inbox = (results[2]['items'] as List<dynamic>? ?? const [])
          .whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      final routes = includeAtlas
          ? (results[3]['routes'] as List<dynamic>? ?? const [])
              .whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList()
          : _atlasRoutes;
      if (!mounted) return;
      setState(() {
        _profile = pilot;
        _stats = stats;
        _sent = sent;
        _atlasRoutes = routes;
        if (includeAtlas) _atlasLoaded = true;
        _unread = inbox.where((item) => item['status'] == 'DELIVERED').length;
        _firstFlightState = results[0]['firstFlightState']?.toString();
        _firstFlight = results[0]['firstFlight'] as Map<String, dynamic>? ?? {};
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is PaperPlaneApiException
            ? error.message
            : 'Não foi possível sincronizar o painel do piloto.';
      });
    }
  }

  Future<void> _launchSavedFirstFlight() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => FirstFlightWorkshopScreen(
          initialMessage: _firstFlight['message']?.toString() ?? '',
          initialPlaneModel: _firstFlight['planeModel']?.toString() ?? 'DART',
        ),
      ),
    );
    if (result?['completed'] == true) {
      final airplaneId = result?['airplaneId']?.toString();
      await _refresh();
      if (mounted && airplaneId != null && airplaneId.isNotEmpty) {
        ppPush(context, FlightScreen(airplaneId: airplaneId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _profile['pilot_name']?.toString();
    final displayName = name == null || name.isEmpty ? PaperPlaneLocale.translate('Piloto') : name;
    final handle = _profile['pilot_handle']?.toString();
    final received = int.tryParse(_stats['received']?.toString() ?? '') ?? 0;
    final sentCount = int.tryParse(_stats['sent']?.toString() ?? '') ?? _sent.length;
    final active = _sent.where((plane) => ['QUEUED', 'FLYING'].contains(plane['status'])).length;

    return RefreshIndicator(
      color: ppBlueLight,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Row(children: [
            InkWell(
              onTap: () => ppPush(context, const ProfilePage()),
              borderRadius: BorderRadius.circular(30),
              child: PilotAvatar(
                fallbackLabel: displayName,
                imageUrl: _profile['avatar_url']?.toString(),
                size: 46,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PlaneText('Olá, ' + displayName,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  PlaneText(handle == null || handle.isEmpty ? 'PAPER PLANE' : '@$handle',
                    style: const TextStyle(color: ppBlueLight, fontSize: 11, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  tooltip: PaperPlaneLocale.translate('Caixa de entrada'),
                  onPressed: widget.onOpenInbox,
                  icon: const Icon(Icons.notifications_none_rounded, color: ppBlueLight, size: 25),
                ),
                if (_unread > 0)
                  Positioned(
                    right: 7,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(color: Color(0xFFFF4D78), shape: BoxShape.circle),
                      child: PlaneText(_unread.toString(), style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.w900)),
                    ),
                  ),
              ],
            ),
            IconButton(
              tooltip: PaperPlaneLocale.translate('Mais'),
              onPressed: widget.onOpenMore,
              icon: const Icon(Icons.grid_view_rounded, color: Colors.white70),
            ),
          ]),
          const SizedBox(height: 18),
          PlaneText('O teu mundo, a uma mensagem de distância.',
            style: const TextStyle(fontSize: 24, height: 1.08, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
          const SizedBox(height: 5),
          const PlaneText('Descobre pessoas, ideias e culturas em todo o mundo.',
            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.45)),
          const SizedBox(height: 16),
          Container(
            height: 264,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(27),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0B3470), Color(0xFF0B1A46), Color(0xFF211044)],
              ),
              border: Border.all(color: ppBlueLight.withOpacity(0.40)),
              boxShadow: [
                BoxShadow(color: ppBlue.withOpacity(0.22), blurRadius: 26, offset: const Offset(0, 10)),
                BoxShadow(color: const Color(0xFF8139ED).withOpacity(0.12), blurRadius: 32, offset: const Offset(0, 8)),
              ],
            ),
            child: Stack(children: [
              Positioned.fill(
                child: IgnorePointer(child: AnimatedFleetGlobe(routes: _atlasRoutes)),
              ),
              Positioned(
                top: 14,
                left: 15,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xCC07142D),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: ppBlueLight.withOpacity(0.30)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF40F3B0), shape: BoxShape.circle)),
                    const SizedBox(width: 7),
                    const PlaneText('VOOS ACTIVOS', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1)),
                    const SizedBox(width: 7),
                    PlaneText(active.toString(), style: const TextStyle(color: ppBlueLight, fontSize: 10, fontWeight: FontWeight.w900)),
                  ]),
                ),
              ),
              Positioned(
                left: 15,
                right: 15,
                bottom: 14,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const PlaneText('Ligações sem fronteiras',
                            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 3),
                          const PlaneText('Um avião pode aproximar pessoas de qualquer parte do mundo.',
                            style: TextStyle(color: Colors.white70, fontSize: 10, height: 1.3)),
                        ],
                      ),
                    ),
                    const Icon(Icons.public_rounded, color: ppBlueLight, size: 27),
                  ],
                ),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          GoldButton(label: 'Enviar mensagem', icon: Icons.send_rounded, onPressed: widget.onWrite, height: 62),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _featureCard(
              icon: Icons.public_rounded,
              title: 'Open Sky',
              subtitle: 'Mensagens públicas',
              gradient: const [Color(0xFF143B83), Color(0xFF31206F)],
              onTap: widget.onExplore,
            )),
            const SizedBox(width: 10),
            Expanded(child: _featureCard(
              icon: Icons.stars_rounded,
              title: 'Quiz do mundo',
              subtitle: 'Joga e ganha XP',
              gradient: const [Color(0xFF38206D), Color(0xFF142C62)],
              onTap: () => ppPush(context, const QuizScreen()),
            )),
          ]),
          if (_firstFlightState == 'READY_TO_LAUNCH') ...[
            const SizedBox(height: 13),
            GlassPanel(
              highlight: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.flight_takeoff_rounded, color: ppBlueLight, size: 24),
                  SizedBox(width: 9),
                  Expanded(child: PlaneText('O teu primeiro avião está pronto',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14))),
                ]),
                const SizedBox(height: 7),
                const PlaneText('A tua primeira mensagem está guardada. Podes terminar a preparação e lançar o avião.',
                  style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.4)),
                const SizedBox(height: 10),
                GoldButton(label: 'Retomar primeiro voo', icon: Icons.rocket_launch_rounded,
                  onPressed: _launchSavedFirstFlight, height: 48),
              ]),
            ),
          ],
          const SizedBox(height: 15),
          GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 14),
            child: Row(children: [
              Expanded(child: _homeStat(Icons.flight_takeoff_rounded, 'Voos', sentCount.toString())),
              Container(width: 1, height: 52, color: Colors.white12),
              Expanded(child: _homeStat(Icons.mark_email_read_outlined, 'Recebidas', received.toString())),
              Container(width: 1, height: 52, color: Colors.white12),
              Expanded(child: _homeStat(Icons.mark_email_unread_outlined, 'Por ler', _unread.toString())),
            ]),
          ),
          const SizedBox(height: 14),
          Row(children: [
            const Expanded(child: PlaneText('Voos em andamento', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
            TextButton(onPressed: widget.onOpenFriends, child: const PlaneText('Amigos')),
          ]),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(18), child: CircularProgressIndicator(color: ppBlueLight)))
          else if (_error != null)
            GlassPanel(
              child: Column(children: [
                const Icon(Icons.cloud_off_outlined, color: Colors.orangeAccent, size: 29),
                const SizedBox(height: 7),
                PlaneText(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh), label: const PlaneText('Tentar novamente')),
              ]),
            )
          else if (_sent.where((plane) => ['QUEUED', 'FLYING'].contains(plane['status'])).isEmpty)
            const GlassPanel(child: PlaneText('Não tens aviões em viagem neste momento.',
              style: TextStyle(color: Colors.white60, fontSize: 11)))
          else
            for (final plane in _sent.where((item) => ['QUEUED', 'FLYING'].contains(item['status'])).take(2)) ...[
              const SizedBox(height: 8),
              InkWell(
                onTap: () => ppPush(context, FlightScreen(airplaneId: plane['id'].toString())),
                borderRadius: BorderRadius.circular(17),
                child: GlassPanel(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    const Icon(Icons.flight_rounded, color: ppBlueLight, size: 24),
                    const SizedBox(width: 10),
                    Expanded(child: PlaneText(
                      plane['status'] == 'QUEUED'
                        ? 'À procura de destinatário'
                        : 'Em viagem · ' + (plane['flight_distance_km']?.toString() ?? 'a calcular') + ' km',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11))),
                    const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                  ]),
                ),
              ),
            ],
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: widget.onOpenFriends,
              icon: const Icon(Icons.people_alt_outlined, size: 17),
              label: const PlaneText('Conhece novos amigos'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _featureCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Color> gradient,
    required VoidCallback onTap,
  }) {
    return GlassPanel(
      padding: EdgeInsets.zero,
      radius: 20,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 112,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: gradient),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Icon(icon, color: ppBlueLight, size: 25),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              PlaneText(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
              PlaneText(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 9)),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _homeStat(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(children: [
      Icon(icon, color: ppBlueLight, size: 18),
      const SizedBox(height: 5),
      PlaneText(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 9, color: Colors.white60)),
      const SizedBox(height: 2),
      PlaneText(value, style: const TextStyle(fontSize: 21, color: Colors.white, fontWeight: FontWeight.w900)),
    ]),
  );
}

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      title: 'Mais',
      action: IconButton(
        tooltip: PaperPlaneLocale.translate('Definições'),
        onPressed: () => ppPush(context, const SettingsScreen()),
        icon: const Icon(Icons.settings_rounded, color: ppBlueLight),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(23),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0F3B80), Color(0xFF31206D), Color(0xFF101A43)],
              ),
              border: Border.all(color: ppBlueLight.withOpacity(0.26)),
            ),
            child: const Row(children: [
              Icon(Icons.public_rounded, color: ppBlueLight, size: 37),
              SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                PlaneText('Descobre mais do mundo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                SizedBox(height: 4),
                PlaneText('Ferramentas, coleções e controlos da conta num só lugar.',
                  style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.35)),
              ])),
            ]),
          ),
          const SizedBox(height: 16),
          const SectionTitle('Descobrir'),
          const _MoreEntry(
            icon: Icons.public_rounded, color: Color(0xFF36CFFF),
            title: 'Atlas mundial', subtitle: 'Explora países e rotas dos voos',
            destination: SkyAtlasScreen(),
          ),
          const SizedBox(height: 9),
          const _MoreEntry(
            icon: Icons.quiz_rounded, color: Color(0xFFAC80FF),
            title: 'Quiz do mundo', subtitle: 'Testa os teus conhecimentos e ganha XP',
            destination: QuizScreen(),
          ),
          const SizedBox(height: 9),
          const _MoreEntry(
            icon: Icons.collections_bookmark_rounded, color: Color(0xFFFFA85B),
            title: 'Coleções de voos', subtitle: 'Guarda os locais alcançados pelos teus voos',
            destination: CollectionScreen(),
          ),
          const SectionTitle('O teu Paper Plane'),
          const _MoreEntry(
            icon: Icons.inbox_rounded, color: Color(0xFF36CFFF),
            title: 'Caixa de entrada', subtitle: 'Lê cartas e acompanha os teus aviões',
            destination: InboxPage(),
          ),
          const SizedBox(height: 9),
          const _MoreEntry(
            icon: Icons.person_rounded, color: Color(0xFFBA8BFF),
            title: 'O meu perfil', subtitle: 'Edita o teu perfil e a fotografia',
            destination: ProfilePage(),
          ),
          const SizedBox(height: 9),
          const _MoreEntry(
            icon: Icons.settings_rounded, color: Color(0xFF8BA8FF),
            title: 'Definições', subtitle: 'Idioma e preferências da aplicação',
            destination: SettingsScreen(),
          ),
          const SizedBox(height: 9),
          const _MoreEntry(
            icon: Icons.shield_rounded, color: Color(0xFF52D6B5),
            title: 'Segurança e privacidade', subtitle: 'Bloqueios, denúncias e controlos de privacidade',
            destination: SafetyScreen(),
          ),
          const SizedBox(height: 9),
          const _MoreEntry(
            icon: Icons.help_rounded, color: Color(0xFF58C9FF),
            title: 'Ajuda e suporte', subtitle: 'Contacta a equipa e acompanha os pedidos',
            destination: SupportScreen(),
          ),
          const SizedBox(height: 9),
          const _MoreEntry(
            icon: Icons.manage_accounts_rounded, color: Color(0xFFB08DFF),
            title: 'Conta', subtitle: 'Início de sessão e gestão da conta',
            destination: AccountScreen(),
          ),
        ],
      ),
    );
  }
}

class _MoreEntry extends StatelessWidget {
  const _MoreEntry({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.destination,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget destination;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: EdgeInsets.zero,
      radius: 17,
      child: InkWell(
        onTap: () => ppPush(context, destination),
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                color: color.withOpacity(0.15),
                border: Border.all(color: color.withOpacity(0.22)),
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              PlaneText(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
              const SizedBox(height: 3),
              PlaneText(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 10)),
            ])),
            const Icon(Icons.chevron_right_rounded, color: Colors.white54, size: 21),
          ]),
        ),
      ),
    );
  }
}

class WritePlaneScreen extends StatefulWidget {
  const WritePlaneScreen({super.key});
  @override
  State<WritePlaneScreen> createState() => _WritePlaneScreenState();
}

class _WritePlaneScreenState extends State<WritePlaneScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _message = TextEditingController();
  String _mood = 'Esperança';
  String _visibility = 'Aleatório 1-para-1';
  bool _allowReply = true;
  String _destination = 'Qualquer lugar do mundo';
  late final AnimationController _previewFlight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat(reverse: true);

  void _insertEmoji(String emoji) {
    final value = _message.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final next = value.text.replaceRange(selection.start, selection.end, emoji);
    if (next.runes.length > 200) return;
    _message.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: selection.start + emoji.length),
    );
  }

  @override
  void dispose() {
    _previewFlight.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_message.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: PlaneText('Escreve uma mensagem antes de lançar o avião.')));
      return;
    }
    if (!FirebaseRuntime.isInitialized || !PaperPlaneApi.isConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: PlaneText('Não foi possível iniciar: liga a configuração Firebase e o servidor Cloudflare.')),
      );
      return;
    }

    var launchDialogOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const LaunchDialog(),
    );
    try {
      await PaperPlaneAuth.requireSignedInPilot();
      var profileResult = await PaperPlaneApi.instance.getProfile();
      var pilot = profileResult['pilot'] as Map<String, dynamic>? ?? const {};
      if (pilot['profile_completed'] != 1) {
        if (mounted) Navigator.of(context).pop();
        launchDialogOpen = false;
        final completed = await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => const PilotProfileSetupScreen()),
        );
        if (completed != true) return;
        profileResult = await PaperPlaneApi.instance.getProfile();
        pilot = profileResult['pilot'] as Map<String, dynamic>? ?? const {};
      }

      final result = await PaperPlaneApi.instance.sendPlane(
        message: _message.text.trim(),
        language: pilot['preferred_language']?.toString() ?? pilot['language']?.toString() ?? 'pt',
        mood: _mood,
        visibility: _visibility,
        destinationCountry: switch (_destination) {
          'Japão' => 'JP',
          'Portugal' => 'PT',
          'Brasil' => 'BR',
          _ => null,
        },
        allowReply: _allowReply,
      );

      if (!mounted) return;
      Navigator.of(context).pop();
      launchDialogOpen = false;
      final airplane = result['airplane'] as Map<String, dynamic>? ?? const {};
      final id = airplane['id']?.toString();
      if (id == null || id.isEmpty) {
        throw const PaperPlaneApiException('AIRPLANE_NOT_CREATED', 'O servidor não confirmou a criação do avião.');
      }
      final isPublic = PaperPlaneApi.isPublicVisibility(_visibility);
      if (isPublic) {
        Navigator.of(context).pop();
        final status = airplane['status']?.toString().toUpperCase();
        final moderation = airplane['moderation']?.toString().toUpperCase();
        if (status == 'DELIVERED' && moderation == 'SAFE') {
          PaperPlaneNotifications.onOpenOpenSky?.call();
          PaperPlaneNotifications.scaffoldMessengerKey.currentState?.showSnackBar(
            const SnackBar(content: PlaneText('Avião publicado no Open Sky.')),
          );
        } else if (status == 'PENDING_MODERATION' || moderation == 'PENDING') {
          PaperPlaneNotifications.scaffoldMessengerKey.currentState?.showSnackBar(
            const SnackBar(content: PlaneText('O teu avião foi guardado e aguarda a verificação automática. Aparecerá no Open Sky se for aprovado.')),
          );
        } else if (status == 'HELD_REVIEW' || moderation == 'REVIEW') {
          PaperPlaneNotifications.scaffoldMessengerKey.currentState?.showSnackBar(
            const SnackBar(content: PlaneText('A tua publicação foi retida para revisão da equipa. Só aparecerá no Open Sky se for aprovada.')),
          );
        } else {
          PaperPlaneNotifications.scaffoldMessengerKey.currentState?.showSnackBar(
            const SnackBar(content: PlaneText('O servidor recebeu o pedido, mas ainda não confirmou a publicação. Atualiza o Open Sky mais tarde.')),
          );
        }
        return;
      }
      ppPush(context, FlightScreen(airplaneId: id));
    } catch (error) {
      if (!mounted) return;
      if (launchDialogOpen && Navigator.of(context).canPop()) Navigator.of(context).pop();
      final message = error is PaperPlaneApiException
          ? error.message
          : 'Não foi possível lançar o avião. Verifica a ligação e tenta novamente.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      title: 'Enviar mensagem',
      action: IconButton(onPressed: _send, icon: const Icon(Icons.send_rounded, color: ppGoldBright)),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          Container(
            height: 132,
            margin: const EdgeInsets.only(bottom: 15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: ppGold.withOpacity(0.32)),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF18365A), Color(0xFF0B1A31), Color(0xFF071225)],
              ),
              boxShadow: [BoxShadow(color: ppGold.withOpacity(0.08), blurRadius: 22, spreadRadius: 1)],
            ),
            child: Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(right: 15, top: 10, child: Icon(Icons.auto_awesome, color: ppGoldBright.withOpacity(0.45), size: 18)),
              Positioned(left: 20, bottom: 18, child: Icon(Icons.star_rounded, color: Colors.white.withOpacity(0.22), size: 8)),
              Positioned(left: 78, top: 28, child: Icon(Icons.star_rounded, color: ppGold.withOpacity(0.45), size: 10)),
              Positioned(
                left: 18,
                bottom: 17,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                  PlaneText('ESCREVE A TUA MENSAGEM', style: TextStyle(color: ppGoldBright, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                  SizedBox(height: 5),
                  PlaneText('Escreve uma mensagem e deixa-a voar pelo mundo.', style: TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ),
              Positioned(
                right: 28,
                top: 14,
                child: AnimatedBuilder(
                  animation: _previewFlight,
                  builder: (_, child) => Transform.translate(
                    offset: Offset(-_previewFlight.value * 32, _previewFlight.value * 15),
                    child: Transform.rotate(
                      angle: -0.12 + _previewFlight.value * 0.18,
                      child: child,
                    ),
                  ),
                  child: const AnimatedPlane(width: 86),
                ),
              ),
              Positioned(
                right: 85,
                bottom: 12,
                child: Container(width: 85, height: 1, color: ppGold.withOpacity(0.18)),
              ),
            ]),
          ),
          Container(
            height: 250,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF101D42),
              border: Border.all(color: ppBlueLight.withOpacity(0.28)),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: ppGold.withOpacity(0.13), blurRadius: 18)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _message,
                    maxLength: 200,
                    maxLines: null,
                    expands: true,
                    style: const TextStyle(color: Colors.white, fontSize: 18, height: 1.45),
                    decoration: InputDecoration(
                      hintText: PaperPlaneLocale.translate('Escreve algo gentil...'),
                      hintStyle: const TextStyle(color: Color(0xFF91A8CC)),
                      border: InputBorder.none,
                      counterText: '',
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomRight,
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _message,
                    builder: (_, value, __) => PlaneText(
                      value.text.length.toString() + '/200',
                      style: const TextStyle(color: Color(0xFF8A7856), fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            const Expanded(child: PlaneText('Expressa-te com um símbolo', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700))),
            TextButton(
              onPressed: () => _insertEmoji(' ✨'),
              child: const PlaneText('Adicionar ✨', style: TextStyle(color: ppGoldBright, fontSize: 11)),
            ),
          ]),
          Wrap(
            spacing: 7,
            children: ['😊', '💌', '🌍', '❤️', '🌙', '🌸'].map((emoji) => ActionChip(
              label: PlaneText(emoji, style: const TextStyle(fontSize: 17)),
              backgroundColor: const Color(0xFF172844),
              side: BorderSide(color: ppGold.withOpacity(0.22)),
              onPressed: () => _insertEmoji(emoji),
            )).toList(),
          ),
          const SectionTitle('Escolhe o sentimento'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['Felicidade', 'Tristeza', 'Esperança', 'Carinho'].map((mood) {
              final selected = _mood == mood;
              return ChoiceChip(
                selected: selected,
                label: PlaneText(mood),
                avatar: Icon(_moodIcon(mood), size: 17),
                onSelected: (_) => setState(() => _mood = mood),
                selectedColor: ppGold.withOpacity(0.22),
                side: BorderSide(color: selected ? ppGold : Colors.white24),
                labelStyle: TextStyle(color: selected ? ppGoldBright : Colors.white70),
              );
            }).toList(),
          ),
          const SectionTitle('Visibilidade'),
          GlassPanel(
            padding: const EdgeInsets.all(8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Público', label: PlaneText('Público'), icon: Icon(Icons.public)),
                ButtonSegment(value: 'Aleatório 1-para-1', label: PlaneText('Aleatório'), icon: Icon(Icons.person_outline)),
              ],
              selected: {_visibility},
              onSelectionChanged: (value) => setState(() => _visibility = value.first),
              showSelectedIcon: false,
              style: ButtonStyle(
                foregroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? ppInk : Colors.white70),
                backgroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? ppGold : Colors.transparent),
              ),
            ),
          ),
          const SectionTitle('Destino'),
          GlassPanel(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.public, color: ppGoldBright, size: 30),
              title: const PlaneText('Destino'),
              subtitle: PlaneText(_destination, style: const TextStyle(color: Colors.white70)),
              trailing: const Icon(Icons.chevron_right, color: ppGold),
              onTap: _chooseDestination,
            ),
          ),
          const SizedBox(height: 12),
          GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: ppGold,
              title: const PlaneText('Permitir resposta'),
              subtitle: const PlaneText('A pessoa poderá responder com outro avião.', style: TextStyle(color: Colors.white60, fontSize: 12)),
              value: _allowReply,
              onChanged: (value) => setState(() => _allowReply = value),
            ),
          ),
          const SizedBox(height: 18),
          GoldButton(label: 'Lançar avião', icon: Icons.send_rounded, onPressed: _send, height: 64),
          const SizedBox(height: 9),
          const PlaneText('Máximo de 200 caracteres. O servidor gere a procura de destinatário, a rota e a entrega.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
        ],
      ),
    );
  }

  IconData _moodIcon(String mood) {
    switch (mood) {
      case 'Felicidade': return Icons.wb_sunny_outlined;
      case 'Tristeza': return Icons.cloud_outlined;
      case 'Carinho': return Icons.favorite_border;
      default: return Icons.auto_awesome;
    }
  }

  Future<void> _chooseDestination() async {
    final destination = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF142542),
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(title: PlaneText('Escolher destino', style: TextStyle(fontWeight: FontWeight.w800))),
          ListTile(leading: const Icon(Icons.public, color: ppGold), title: const PlaneText('Qualquer lugar do mundo'), onTap: () => Navigator.pop(context, 'Qualquer lugar do mundo')),
          ListTile(leading: const Icon(Icons.flag_outlined, color: ppGold), title: const PlaneText('Japão'), onTap: () => Navigator.pop(context, 'Japão')),
          ListTile(leading: const Icon(Icons.flag_outlined, color: ppGold), title: const PlaneText('Portugal'), onTap: () => Navigator.pop(context, 'Portugal')),
          ListTile(leading: const Icon(Icons.flag_outlined, color: ppGold), title: const PlaneText('Brasil'), onTap: () => Navigator.pop(context, 'Brasil')),
        ]),
      ),
    );
    if (destination != null) setState(() => _destination = destination);
  }
}

class LaunchDialog extends StatefulWidget {
  const LaunchDialog({super.key});
  @override
  State<LaunchDialog> createState() => _LaunchDialogState();
}

class _LaunchDialogState extends State<LaunchDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF142542),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (_, __) => Transform.translate(
              offset: Offset(_controller.value * 12, -_controller.value * 8),
              child: const AnimatedPlane(width: 115),
            ),
          ),
          const SizedBox(height: 22),
          const PlaneText('A preparar o teu avião...', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          const SizedBox(height: 8),
          const PlaneText('A dobrar a mensagem e preparar o voo.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 22),
          const LinearProgressIndicator(color: ppGold, backgroundColor: Colors.white12),
        ]),
      ),
    );
  }
}


String _countryName(String? code) {
  const names = <String, String>{
    'MZ': 'Moçambique', 'JP': 'Japão', 'BR': 'Brasil', 'PT': 'Portugal',
    'ZA': 'África do Sul', 'IN': 'Índia', 'TH': 'Tailândia', 'US': 'Estados Unidos',
    'GB': 'Reino Unido', 'FR': 'França', 'DE': 'Alemanha', 'AO': 'Angola',
    'KE': 'Quénia', 'NG': 'Nigéria', 'CA': 'Canadá', 'AU': 'Austrália',
    'TZ': 'Tanzânia', 'ZW': 'Zimbabué', 'ZM': 'Zâmbia', 'MW': 'Maláui',
    'BW': 'Botsuana', 'NA': 'Namíbia', 'LS': 'Lesoto', 'SZ': 'Essuatíni',
    'EG': 'Egito', 'MA': 'Marrocos', 'DZ': 'Argélia', 'TN': 'Tunísia',
    'ET': 'Etiópia', 'UG': 'Uganda', 'RW': 'Ruanda', 'CD': 'RD Congo',
    'CG': 'Congo', 'CM': 'Camarões', 'GH': 'Gana', 'CI': 'Costa do Marfim',
    'SN': 'Senegal', 'CV': 'Cabo Verde', 'ES': 'Espanha', 'IT': 'Itália',
    'NL': 'Países Baixos', 'BE': 'Bélgica', 'CH': 'Suíça', 'AT': 'Áustria',
    'SE': 'Suécia', 'NO': 'Noruega', 'FI': 'Finlândia', 'PL': 'Polónia',
    'GR': 'Grécia', 'TR': 'Turquia', 'RU': 'Rússia', 'CN': 'China',
    'KR': 'Coreia do Sul', 'ID': 'Indonésia', 'MY': 'Malásia', 'SG': 'Singapura',
    'VN': 'Vietname', 'PH': 'Filipinas', 'PK': 'Paquistão', 'BD': 'Bangladesh',
    'NP': 'Nepal', 'SA': 'Arábia Saudita', 'AE': 'Emirados Árabes Unidos',
    'MX': 'México', 'AR': 'Argentina', 'CL': 'Chile', 'CO': 'Colômbia',
    'PE': 'Peru', 'VE': 'Venezuela', 'EC': 'Equador', 'UY': 'Uruguai',
    'NZ': 'Nova Zelândia', 'IE': 'Irlanda', 'IS': 'Islândia',
  };
  if (code == null || code.isEmpty) return 'Outro lugar do mundo';
  return names[code.toUpperCase()] ?? code.toUpperCase();
}

String _countryFlag(String? code) {
  if (code == null || code.length != 2) return '🌍';
  return String.fromCharCodes(code.toUpperCase().codeUnits.map((value) => value + 127397));
}

String _flightTimeLeft(String? arrival) {
  if (arrival == null) return 'A calcular';
  final date = DateTime.tryParse(arrival);
  if (date == null) return 'A calcular';
  final left = date.difference(DateTime.now());
  if (left.isNegative) return 'A concluir';
  final hours = left.inHours;
  final minutes = left.inMinutes.remainder(60);
  if (hours == 0) return minutes.toString() + 'min';
  return hours.toString() + 'h ' + minutes.toString() + 'min';
}


class AnimatedSkyFlight extends StatefulWidget {
  const AnimatedSkyFlight({super.key});
  @override
  State<AnimatedSkyFlight> createState() => _AnimatedSkyFlightState();
}

class _AnimatedSkyFlightState extends State<AnimatedSkyFlight> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) => CustomPaint(
        painter: _SkyFlightPainter(progress: _controller.value),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _SkyFlightPainter extends CustomPainter {
  const _SkyFlightPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, const Radius.circular(20)),
      Paint()..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF142C4B), Color(0xFF071225)],
      ).createShader(bounds),
    );

    final random = math.Random(41);
    for (var i = 0; i < 44; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final opacity = 0.16 + random.nextDouble() * 0.45;
      canvas.drawCircle(
        Offset(x, y),
        0.5 + random.nextDouble() * 1.1,
        Paint()..color = (i % 9 == 0 ? ppGoldBright : Colors.white).withOpacity(opacity),
      );
    }

    final path = Path()
      ..moveTo(size.width * 0.07, size.height * 0.78)
      ..cubicTo(
        size.width * 0.28, size.height * 0.08,
        size.width * 0.58, size.height * 0.98,
        size.width * 0.91, size.height * 0.22,
      );
    final metric = path.computeMetrics().first;
    final trail = metric.extractPath(0, metric.length * progress);
    canvas.drawPath(trail, Paint()
      ..color = ppGold.withOpacity(0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawPath(trail, Paint()
      ..color = ppGoldBright.withOpacity(0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round);

    final tangent = metric.getTangentForOffset(metric.length * progress);
    if (tangent != null) {
      canvas.save();
      canvas.translate(tangent.position.dx, tangent.position.dy);
      canvas.rotate(tangent.angle + math.pi / 2);
      final plane = Path()
        ..moveTo(0, -15)
        ..lineTo(8, 10)
        ..lineTo(0, 6)
        ..lineTo(-8, 10)
        ..close();
      canvas.drawPath(plane, Paint()
        ..color = ppGold.withOpacity(0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
      canvas.drawPath(plane, Paint()..color = ppPaper);
      canvas.drawPath(plane, Paint()..color = ppGoldBright..style = PaintingStyle.stroke..strokeWidth = 1.2);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SkyFlightPainter oldDelegate) => oldDelegate.progress != progress;
}

class AnimatedGlobeFlight extends StatefulWidget {
  const AnimatedGlobeFlight({
    super.key,
    required this.route,
    required this.progress,
  });

  final Map<String, dynamic>? route;
  final double progress;

  @override
  State<AnimatedGlobeFlight> createState() => _AnimatedGlobeFlightState();
}

class _AnimatedGlobeFlightState extends State<AnimatedGlobeFlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  )..repeat();

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _motion,
      builder: (context, child) => CustomPaint(
        painter: GlobeFlightPainter(
          route: widget.route,
          progress: widget.progress,
          rotation: math.sin(_motion.value * math.pi * 2) * 5.0,
          pulse: (math.sin(_motion.value * math.pi * 2 * 1.4) + 1) / 2,
        ),
        child: child,
      ),
      child: Center(
        child: widget.route == null
            ? Icon(Icons.public_rounded, size: 44, color: ppGold.withOpacity(0.65))
            : const SizedBox.shrink(),
      ),
    );
  }
}

class GlobeFlightPainter extends CustomPainter {
  const GlobeFlightPainter({
    this.route,
    this.progress = 0,
    this.rotation = 0,
    this.pulse = 0,
  });

  final Map<String, dynamic>? route;
  final double progress;
  final double rotation;
  final double pulse;

  // Simplified Natural-Earth-style silhouettes, stored as longitude/latitude.
  // The globe is an illustrative world map, not a GPS map or country-boundary database.
  static const List<List<Offset>> _continents = [
    [
      Offset(-168, 70), Offset(-150, 72), Offset(-137, 61), Offset(-130, 53),
      Offset(-124, 48), Offset(-124, 40), Offset(-117, 32), Offset(-107, 27),
      Offset(-98, 20), Offset(-90, 16), Offset(-83, 9), Offset(-78, 18),
      Offset(-66, 45), Offset(-55, 52), Offset(-62, 61), Offset(-84, 70),
      Offset(-113, 74), Offset(-142, 72),
    ],
    [
      Offset(-81, 12), Offset(-71, 10), Offset(-62, 7), Offset(-51, -1),
      Offset(-45, -13), Offset(-49, -24), Offset(-58, -36), Offset(-67, -55),
      Offset(-74, -49), Offset(-78, -28), Offset(-80, -7),
    ],
    [
      Offset(-18, 35), Offset(-5, 37), Offset(10, 36), Offset(26, 32),
      Offset(34, 22), Offset(43, 11), Offset(50, -12), Offset(40, -34),
      Offset(20, -35), Offset(8, -28), Offset(-1, -12), Offset(-11, 4),
      Offset(-17, 20),
    ],
    [
      Offset(-10, 36), Offset(-4, 44), Offset(8, 48), Offset(15, 56),
      Offset(28, 61), Offset(42, 56), Offset(55, 62), Offset(72, 70),
      Offset(96, 75), Offset(121, 70), Offset(143, 58), Offset(150, 48),
      Offset(137, 39), Offset(124, 32), Offset(116, 22), Offset(104, 8),
      Offset(91, 7), Offset(80, 18), Offset(68, 24), Offset(56, 25),
      Offset(45, 40), Offset(31, 37), Offset(20, 42), Offset(8, 37),
    ],
    [
      Offset(68, 26), Offset(79, 29), Offset(89, 24), Offset(91, 17),
      Offset(84, 7), Offset(78, 8), Offset(73, 17),
    ],
    [
      Offset(112, -11), Offset(128, -10), Offset(145, -17), Offset(154, -28),
      Offset(146, -39), Offset(132, -44), Offset(116, -35), Offset(112, -22),
    ],
    [
      Offset(-52, 82), Offset(-30, 82), Offset(-20, 75), Offset(-40, 60),
      Offset(-54, 60), Offset(-64, 70),
    ],
    [
      Offset(45, -13), Offset(50, -15), Offset(49, -25), Offset(43, -25),
      Offset(40, -18),
    ],
    [
      Offset(95, 6), Offset(108, 8), Offset(119, 3), Offset(124, -5),
      Offset(116, -9), Offset(105, -7),
    ],
  ];

  Offset? _project(
    double lat,
    double lng,
    double centerLat,
    double centerLng,
    Offset center,
    double radius,
  ) {
    const radians = math.pi / 180;
    final latitude = lat * radians;
    final longitude = lng * radians;
    final centerLatitude = centerLat * radians;
    final centerLongitude = centerLng * radians;
    final delta = longitude - centerLongitude;
    final x = math.cos(latitude) * math.sin(delta);
    final y = math.sin(latitude) * math.cos(centerLatitude) -
        math.cos(latitude) * math.cos(delta) * math.sin(centerLatitude);
    final z = math.sin(latitude) * math.sin(centerLatitude) +
        math.cos(latitude) * math.cos(delta) * math.cos(centerLatitude);
    if (z < -0.02) return null;
    return Offset(center.dx + x * radius, center.dy - y * radius);
  }

  double _visibilityDepth(
    Offset point,
    double centerLat,
    double centerLng,
  ) {
    const radians = math.pi / 180;
    final latitude = point.dy * radians;
    final longitude = point.dx * radians;
    final centerLatitude = centerLat * radians;
    final centerLongitude = centerLng * radians;
    final delta = longitude - centerLongitude;
    return math.sin(latitude) * math.sin(centerLatitude) +
        math.cos(latitude) * math.cos(delta) * math.cos(centerLatitude);
  }

  Offset _horizonIntersection(
    Offset first,
    Offset second,
    double centerLat,
    double centerLng,
  ) {
    var low = 0.0;
    var high = 1.0;
    final firstVisible = _visibilityDepth(first, centerLat, centerLng) >= 0;
    for (var i = 0; i < 18; i++) {
      final middle = (low + high) / 2;
      final candidate = Offset(
        first.dx + (second.dx - first.dx) * middle,
        first.dy + (second.dy - first.dy) * middle,
      );
      final candidateVisible = _visibilityDepth(candidate, centerLat, centerLng) >= 0;
      if (candidateVisible == firstVisible) {
        low = middle;
      } else {
        high = middle;
      }
    }
    final t = (low + high) / 2;
    return Offset(
      first.dx + (second.dx - first.dx) * t,
      first.dy + (second.dy - first.dy) * t,
    );
  }

  List<double> _midpoint(Map<String, dynamic> origin, Map<String, dynamic> destination) {
    const radians = math.pi / 180;
    List<double> vector(Map<String, dynamic> point) {
      final lat = (point['lat'] as num).toDouble() * radians;
      final lng = (point['lng'] as num).toDouble() * radians;
      return [math.cos(lat) * math.cos(lng), math.cos(lat) * math.sin(lng), math.sin(lat)];
    }
    final a = vector(origin);
    final b = vector(destination);
    final x = a[0] + b[0];
    final y = a[1] + b[1];
    final z = a[2] + b[2];
    return [
      math.atan2(z, math.sqrt(x * x + y * y)) / radians,
      math.atan2(y, x) / radians,
    ];
  }

  void _drawLand(
    Canvas canvas,
    List<Offset> polygon,
    double centerLat,
    double centerLng,
    Offset center,
    double radius,
  ) {
    if (polygon.length < 3) return;
    final visibleOutline = <Offset>[];
    for (var i = 0; i < polygon.length; i++) {
      final first = polygon[i];
      final second = polygon[(i + 1) % polygon.length];
      final firstVisible = _visibilityDepth(first, centerLat, centerLng) >= 0;
      final secondVisible = _visibilityDepth(second, centerLat, centerLng) >= 0;
      if (firstVisible) visibleOutline.add(first);
      if (firstVisible != secondVisible) {
        visibleOutline.add(_horizonIntersection(first, second, centerLat, centerLng));
      }
    }
    if (visibleOutline.length < 3) return;
    final projected = <Offset>[];
    for (final point in visibleOutline) {
      final value = _project(point.dy, point.dx, centerLat, centerLng, center, radius);
      if (value != null) projected.add(value);
    }
    if (projected.length < 3) return;
    final path = Path()..moveTo(projected.first.dx, projected.first.dy);
    for (final point in projected.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    path.close();

    final bounds = path.getBounds();
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF1ABCEB).withOpacity(0.20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF214568),
            Color(0xFF112F50),
            Color(0xFF071A32),
          ],
        ).createShader(bounds),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFFD88A).withOpacity(0.62)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.2
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFFE8B5).withOpacity(0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.95
        ..strokeJoin = StrokeJoin.round,
    );

    // Soft city-light clusters follow the coastline; the actual route remains
    // a separate animated layer so it is clear which way the plane is travelling.
    for (var i = 0; i < projected.length; i++) {
      if (i % 2 != 0) continue;
      final point = projected[i];
      final glow = 1.7 + (i % 4) * 0.45;
      canvas.drawCircle(
        point,
        glow * 3.1,
        Paint()
          ..color = const Color(0xFFFFC96A).withOpacity(0.24)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
      );
      canvas.drawCircle(
        point,
        glow * 0.62,
        Paint()..color = const Color(0xFFFFE5A6).withOpacity(0.78),
      );
    }
  }

  void _drawLocation(
    Canvas canvas,
    String? code,
    Map<String, dynamic>? point,
    double centerLat,
    double centerLng,
    Offset center,
    double radius,
    Color markerColor,
    bool destination, {
    String? countryName,
  }) {
    if (point == null || point['lat'] is! num || point['lng'] is! num) return;
    final marker = _project(
      (point['lat'] as num).toDouble(),
      (point['lng'] as num).toDouble(),
      centerLat,
      centerLng,
      center,
      radius,
    );
    if (marker == null) return;

    if (destination) {
      final wave = 7 + pulse * 9;
      canvas.drawCircle(
        marker,
        wave,
        Paint()
          ..color = markerColor.withOpacity(0.28 * (1 - pulse * 0.45))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      canvas.drawCircle(
        marker,
        13 + pulse * 4,
        Paint()
          ..color = markerColor.withOpacity(0.12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    } else {
      canvas.drawCircle(
        marker,
        9,
        Paint()
          ..color = markerColor.withOpacity(0.16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }

    canvas.drawCircle(marker, 4.2, Paint()..color = markerColor);
    canvas.drawCircle(
      marker,
      4.2,
      Paint()
        ..color = Colors.white.withOpacity(0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    if (code != null && code.isNotEmpty) {
      final label = _countryFlag(code) + ' ' + (countryName?.trim().isNotEmpty == true ? countryName! : _countryName(code));
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Color(0xFFF5F0E4),
            fontSize: 9,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: 112);
      final left = (marker.dx + 7).clamp(4.0, math.max(4.0, center.dx * 2 - textPainter.width - 14)).toDouble();
      final top = (marker.dy - 17).clamp(3.0, math.max(3.0, center.dy * 2 - 22)).toDouble();
      final labelRect = Rect.fromLTWH(
        left,
        top,
        textPainter.width + 10,
        textPainter.height + 6,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(labelRect, const Radius.circular(7)),
        Paint()..color = const Color(0xE6102038),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(labelRect, const Radius.circular(7)),
        Paint()
          ..color = markerColor.withOpacity(0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
      textPainter.paint(canvas, Offset(left + 5, top + 3));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width * 0.46, size.height * 0.43).toDouble();
    final origin = route?['origin'];
    final destination = route?['destination'];
    final originMap = origin is Map ? Map<String, dynamic>.from(origin) : null;
    final destinationMap = destination is Map ? Map<String, dynamic>.from(destination) : null;
    final midpoint = originMap != null && destinationMap != null
        ? _midpoint(originMap, destinationMap)
        : <double>[0, 0];
    final centerLat = midpoint[0];
    final centerLng = midpoint[1] + rotation;
    final sphereRect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius + 12,
      Paint()
        ..color = const Color(0xFF20C9FF).withOpacity(0.17)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 34),
    );
    canvas.drawCircle(
      center,
      radius + 8,
      Paint()
        ..color = const Color(0xFFFFC86E).withOpacity(0.13)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 31),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.34, -0.42),
          radius: 1.05,
          colors: [
            Color(0xFF2378A8),
            Color(0xFF0C3A67),
            Color(0xFF051A33),
            Color(0xFF020812),
          ],
          stops: [0, 0.38, 0.76, 1],
        ).createShader(sphereRect),
    );

    canvas.save();
    canvas.clipPath(Path()..addOval(sphereRect));
    canvas.drawCircle(
      Offset(center.dx - radius * 0.32, center.dy - radius * 0.35),
      radius * 0.62,
      Paint()
        ..color = const Color(0xFF9CEBFF).withOpacity(0.055)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );

    final gridPaint = Paint()
      ..color = const Color(0xFF9FCFFF).withOpacity(0.095)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.72;
    for (var factor = -0.75; factor <= 0.75; factor += 0.25) {
      final y = center.dy + radius * factor;
      final rx = radius * math.sqrt(1 - factor * factor);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, y),
          width: rx * 2,
          height: radius * 0.12,
        ),
        gridPaint,
      );
    }
    for (final longitudeScale in [0.36, 0.72, 1.08, 1.45, 1.72]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: radius * longitudeScale,
          height: radius * 2,
        ),
        gridPaint,
      );
    }

    for (final continent in _continents) {
      _drawLand(canvas, continent, centerLat, centerLng, center, radius * 0.99);
    }

    final raw = route?['points'];
    final points = raw is List
        ? raw.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList()
        : <Map<String, dynamic>>[];
    final routePath = Path();
    var pathStarted = false;
    for (final point in points) {
      if (point['lat'] is! num || point['lng'] is! num) continue;
      final projected = _project(
        (point['lat'] as num).toDouble(),
        (point['lng'] as num).toDouble(),
        centerLat,
        centerLng,
        center,
        radius * 0.99,
      );
      if (projected == null) {
        pathStarted = false;
        continue;
      }
      if (!pathStarted) {
        routePath.moveTo(projected.dx, projected.dy);
        pathStarted = true;
      } else {
        routePath.lineTo(projected.dx, projected.dy);
      }
    }

    for (final metric in routePath.computeMetrics()) {
      canvas.drawPath(
        metric.extractPath(0, metric.length),
        Paint()
          ..color = const Color(0xFFFFCA73).withOpacity(0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      canvas.drawPath(
        metric.extractPath(0, metric.length),
        Paint()
          ..color = const Color(0xFFB8F1FF).withOpacity(0.82)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round,
      );
      final completedLength = metric.length * progress.clamp(0.0, 1.0);
      if (completedLength > 0) {
        final completed = metric.extractPath(0, completedLength);
        canvas.drawPath(
          completed,
          Paint()
            ..color = ppGold.withOpacity(0.5)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
        canvas.drawPath(
          completed,
          Paint()
            ..color = ppGoldBright
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    Offset? currentMarker;
    if (points.length > 1) {
      final scaled = progress.clamp(0.0, 1.0) * (points.length - 1);
      final index = math.min(points.length - 2, scaled.floor());
      final fraction = scaled - index;
      final first = points[index];
      final second = points[index + 1];
      if (first['lat'] is num && first['lng'] is num &&
          second['lat'] is num && second['lng'] is num) {
        final lat1 = (first['lat'] as num).toDouble();
        final lng1 = (first['lng'] as num).toDouble();
        final lat2 = (second['lat'] as num).toDouble();
        final lng2 = (second['lng'] as num).toDouble();
        currentMarker = _project(
          lat1 + (lat2 - lat1) * fraction,
          lng1 + (lng2 - lng1) * fraction,
          centerLat,
          centerLng,
          center,
          radius * 0.99,
        );
        final before = _project(lat1, lng1, centerLat, centerLng, center, radius * 0.99);
        final after = _project(lat2, lng2, centerLat, centerLng, center, radius * 0.99);
        if (currentMarker != null) {
          final heading = before != null && after != null
              ? math.atan2(after.dy - before.dy, after.dx - before.dx)
              : 0.0;
          canvas.drawCircle(
            currentMarker,
            17,
            Paint()
              ..color = ppGold.withOpacity(0.22)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
          );
          canvas.save();
          canvas.translate(currentMarker.dx, currentMarker.dy);
          canvas.rotate(heading + math.pi / 2);
          final plane = Path()
            ..moveTo(0, -13)
            ..lineTo(7, 10)
            ..lineTo(0, 6)
            ..lineTo(-7, 10)
            ..close();
          canvas.drawPath(
            plane,
            Paint()
              ..color = ppGold.withOpacity(0.32)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
          );
          canvas.drawPath(plane, Paint()..color = ppPaper);
          canvas.drawPath(
            plane,
            Paint()
              ..color = ppGoldBright
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..strokeJoin = StrokeJoin.round,
          );
          canvas.restore();
        }
      }
    }

    if (originMap != null) {
      _drawLocation(
        canvas,
        route?['originCountry']?.toString(),
        originMap,
        centerLat,
        centerLng,
        center,
        radius * 0.99,
        const Color(0xFF79DBBA),
        false,
        countryName: route?['originName']?.toString(),
      );
    }
    if (destinationMap != null) {
      _drawLocation(
        canvas,
        route?['destinationCountry']?.toString(),
        destinationMap,
        centerLat,
        centerLng,
        center,
        radius * 0.99,
        const Color(0xFFFF5C72),
        true,
        countryName: route?['destinationName']?.toString(),
      );
    }

    if (currentMarker == null && points.isEmpty) {
      canvas.drawCircle(
        center,
        radius * 0.28,
        Paint()
          ..color = ppGold.withOpacity(0.08)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
      );
    }

    canvas.restore();

    // A thin orbital track, with a moving cyan beacon, gives the globe a
    // layered 3D silhouette without hiding the destination route.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.22 + rotation * math.pi / 180);
    final orbitRect = Rect.fromCenter(
      center: Offset.zero,
      width: radius * 2.12,
      height: radius * 0.58,
    );
    canvas.drawOval(
      orbitRect,
      Paint()
        ..color = const Color(0xFF38D9FF).withOpacity(0.46)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35,
    );
    final orbitPhase = pulse * math.pi * 2;
    final orbitBeacon = Offset(
      math.cos(orbitPhase) * radius * 1.06,
      math.sin(orbitPhase) * radius * 0.29,
    );
    canvas.drawCircle(
      orbitBeacon,
      8,
      Paint()
        ..color = const Color(0xFF38D9FF).withOpacity(0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawCircle(
      orbitBeacon,
      2.8,
      Paint()..color = const Color(0xFFB8F7FF),
    );
    canvas.restore();

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius + 5),
      -math.pi * 0.78,
      math.pi * 0.38,
      false,
      Paint()
        ..color = const Color(0xFF53DFFF).withOpacity(0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      center,
      radius + 9,
      Paint()
        ..color = const Color(0xFFFFC86E).withOpacity(0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFFFFD98B).withOpacity(0.62)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius + 3),
      -math.pi * 0.84,
      math.pi * 0.42,
      false,
      Paint()
        ..color = ppGold.withOpacity(0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant GlobeFlightPainter oldDelegate) =>
      oldDelegate.route != route ||
      oldDelegate.progress != progress ||
      oldDelegate.rotation != rotation ||
      oldDelegate.pulse != pulse;
}


class AnimatedFleetGlobe extends StatefulWidget {
  const AnimatedFleetGlobe({super.key, required this.routes});
  final List<Map<String, dynamic>> routes;

  @override
  State<AnimatedFleetGlobe> createState() => _AnimatedFleetGlobeState();
}

class _AnimatedFleetGlobeState extends State<AnimatedFleetGlobe>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 22),
  )..repeat();

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _motion,
    builder: (context, _) => CustomPaint(
      painter: FleetGlobePainter(
        routes: widget.routes,
        rotation: math.sin(_motion.value * math.pi * 2) * 7,
        pulse: (math.sin(_motion.value * math.pi * 2 * 1.3) + 1) / 2,
      ),
      child: const SizedBox.expand(),
    ),
  );
}

class FleetGlobePainter extends CustomPainter {
  const FleetGlobePainter({required this.routes, required this.rotation, required this.pulse});
  final List<Map<String, dynamic>> routes;
  final double rotation;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    final center = Offset(size.width * 0.52, size.height * 0.50);
    final radius = side * 0.39;
    if (radius <= 0) return;

    final globeRect = Rect.fromCircle(center: center, radius: radius);
    final clip = Path()..addOval(globeRect);
    canvas.drawCircle(
      center,
      radius + 7,
      Paint()
        ..color = const Color(0xFF2DABFF).withOpacity(0.12 + pulse * 0.08)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 17),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.38),
          radius: 1.08,
          colors: [Color(0xFF287FC1), Color(0xFF0D376C), Color(0xFF06152F)],
          stops: [0, 0.55, 1],
        ).createShader(globeRect),
    );

    canvas.save();
    canvas.clipPath(clip);
    final helper = const GlobeFlightPainter();
    const centerLat = 12.0;
    final centerLng = rotation;

    // Curved latitude and longitude lines give the sphere depth.
    for (var latitude = -60; latitude <= 60; latitude += 30) {
      final y = center.dy - math.sin(latitude * math.pi / 180) * radius * 0.82;
      final width = radius * 2 * math.cos(latitude * math.pi / 180);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(center.dx, y), width: width, height: radius * 0.18),
        Paint()
          ..color = const Color(0xFF65CFFF).withOpacity(0.10)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7,
      );
    }
    for (var longitude = -60; longitude <= 60; longitude += 30) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(longitude * math.pi / 180);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: radius * 0.58, height: radius * 2),
        Paint()
          ..color = const Color(0xFF65CFFF).withOpacity(0.08)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7,
      );
      canvas.restore();
    }

    // Reuse the existing world silhouette data from the flight tracker.
    for (final continent in GlobeFlightPainter._continents) {
      final path = Path();
      var drawing = false;
      for (final coordinate in continent) {
        final projected = helper._project(
          coordinate.dy, coordinate.dx, centerLat, centerLng, center, radius * 0.94,
        );
        if (projected == null) {
          drawing = false;
          continue;
        }
        if (!drawing) {
          path.moveTo(projected.dx, projected.dy);
          drawing = true;
        } else {
          path.lineTo(projected.dx, projected.dy);
        }
      }
      path.close();
      canvas.drawPath(path, Paint()..color = const Color(0xFF55B9EF).withOpacity(0.30));
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF7DDCFF).withOpacity(0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.65,
      );
    }

    for (final item in routes.take(24)) {
      final route = item['route'] is Map ? Map<String, dynamic>.from(item['route'] as Map) : null;
      final rawPoints = route?['points'];
      if (rawPoints is! List || rawPoints.length < 2) continue;
      final projectedPoints = <Offset?>[];
      for (final raw in rawPoints) {
        if (raw is! Map || raw['lat'] is! num || raw['lng'] is! num) {
          projectedPoints.add(null);
          continue;
        }
        projectedPoints.add(helper._project(
          (raw['lat'] as num).toDouble(),
          (raw['lng'] as num).toDouble(),
          centerLat, centerLng, center, radius * 0.98,
        ));
      }

      final path = Path();
      var drawing = false;
      for (final point in projectedPoints) {
        if (point == null) {
          drawing = false;
          continue;
        }
        if (!drawing) {
          path.moveTo(point.dx, point.dy);
          drawing = true;
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      final status = item['status']?.toString() ?? '';
      final routeColor = status == 'FLYING'
          ? const Color(0xFF65E9FF)
          : const Color(0xFF8CAEFF);
      canvas.drawPath(
        path,
        Paint()
          ..color = routeColor.withOpacity(0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = routeColor.withOpacity(status == 'FLYING' ? 0.88 : 0.50)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round,
      );

      final rawProgress = item['progress'];
      final progress = rawProgress is num ? rawProgress.toDouble().clamp(0.0, 1.0) : 0.0;
      final index = (progress * (projectedPoints.length - 1)).round().clamp(0, projectedPoints.length - 1).toInt();
      Offset? marker;
      for (var offset = 0; offset < projectedPoints.length; offset++) {
        final candidate = projectedPoints[(index - offset).clamp(0, projectedPoints.length - 1).toInt()];
        if (candidate != null) {
          marker = candidate;
          break;
        }
      }
      if (marker == null) continue;
      canvas.drawCircle(
        marker,
        status == 'FLYING' ? 13 + pulse * 2 : 8,
        Paint()
          ..color = routeColor.withOpacity(status == 'FLYING' ? 0.28 : 0.16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawCircle(marker, 2.5, Paint()..color = Colors.white);

      final before = projectedPoints[(index - 1).clamp(0, projectedPoints.length - 1).toInt()] ?? marker;
      final after = projectedPoints[(index + 1).clamp(0, projectedPoints.length - 1).toInt()] ?? marker;
      final angle = math.atan2(after.dy - before.dy, after.dx - before.dx);
      canvas.save();
      canvas.translate(marker.dx, marker.dy);
      canvas.rotate(angle + math.pi / 2);
      final plane = Path()
        ..moveTo(0, -8)
        ..lineTo(5.2, 6)
        ..lineTo(0, 3.8)
        ..lineTo(-5.2, 6)
        ..close();
      canvas.drawPath(plane, Paint()..color = routeColor);
      canvas.drawPath(
        plane,
        Paint()
          ..color = Colors.white.withOpacity(0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7,
      );
      canvas.restore();
    }
    canvas.restore();

    // The moving orbital beacon keeps the globe alive when the account has no routes yet.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.28 + rotation * math.pi / 180);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: radius * 2.18, height: radius * 0.56),
      Paint()
        ..color = const Color(0xFF36D8FF).withOpacity(0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final phase = pulse * math.pi * 2;
    final beacon = Offset(math.cos(phase) * radius * 1.09, math.sin(phase) * radius * 0.28);
    canvas.drawCircle(
      beacon, 8,
      Paint()
        ..color = const Color(0xFF42DCFF).withOpacity(0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawCircle(beacon, 2.5, Paint()..color = const Color(0xFFB8F7FF));
    canvas.restore();

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFF85E9FF).withOpacity(0.70)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius + 4),
      -math.pi * 0.82,
      math.pi * 0.42,
      false,
      Paint()
        ..color = const Color(0xFF53DFFF).withOpacity(0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant FleetGlobePainter oldDelegate) =>
      oldDelegate.routes != routes ||
      oldDelegate.rotation != rotation ||
      oldDelegate.pulse != pulse;
}

class FlightScreen extends StatefulWidget {
  const FlightScreen({super.key, required this.airplaneId});
  final String airplaneId;

  @override
  State<FlightScreen> createState() => _FlightScreenState();
}

class _FlightScreenState extends State<FlightScreen> {
  Map<String, dynamic>? _flight;
  String? _error;
  bool _loading = true;
  Timer? _poller;
  Timer? _ticker;
  bool _openingChama = false;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poller = Timer.periodic(const Duration(seconds: 12), (_) => _refresh());
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _flight != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _poller?.cancel();
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _cancelFlight() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF172844),
        title: const PlaneText('Cancelar avião?'),
        content: const PlaneText('O servidor vai parar a procura ou o voo antes da entrega.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const PlaneText('Continuar voo')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB94E64)),
            child: const PlaneText('Cancelar voo'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await PaperPlaneApi.instance.cancelAirplane(widget.airplaneId);
      if (!mounted) return;
      await _refresh();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: PlaneText('O avião foi cancelado.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: PlaneText(error is PaperPlaneApiException ? error.message : 'Não foi possível cancelar o avião.'),
      ));
    }
  }

  Future<void> _deleteFlight() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF172844),
        title: const PlaneText('Eliminar do histórico?'),
        content: const PlaneText('O avião deixa de aparecer no teu histórico. A cópia já entregue à outra pessoa mantém-se.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const PlaneText('Manter')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB94E64)),
            child: const PlaneText('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await PaperPlaneApi.instance.deleteAirplane(widget.airplaneId);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: PlaneText(error is PaperPlaneApiException ? error.message : 'Não foi possível eliminar o avião.'),
      ));
    }
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final response = await PaperPlaneApi.instance.getAirplaneFlight(widget.airplaneId);
      if (!mounted) return;
      final latest = response['flight'] as Map<String, dynamic>?;
      setState(() {
        _flight = latest;
        _error = null;
        _loading = false;
      });
      final status = latest?['status']?.toString() ?? '';
      final conversationId = latest?['conversationId']?.toString() ?? '';
      if (!_openingChama &&
          conversationId.isNotEmpty &&
          ['DELIVERED', 'READ', 'RESPONDED'].contains(status)) {
        _openingChama = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => ChamaConversationScreen(
                conversationId: conversationId,
                fallbackName: 'Copiloto',
                fallbackHandle: 'copiloto',
              ),
            ),
          );
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is PaperPlaneApiException ? error.message : 'Não foi possível atualizar o voo pela internet.';
        _loading = false;
      });
    } finally {
      _refreshing = false;
    }
  }

  double get _progress {
    final flight = _flight;
    if (flight == null) return 0;
    final status = flight['status']?.toString() ?? '';
    if (['DELIVERED', 'READ', 'RESPONDED'].contains(status)) return 1;
    final started = DateTime.tryParse(flight['startedAt']?.toString() ?? '');
    final arrival = DateTime.tryParse(flight['estimatedArrivalAt']?.toString() ?? '');
    if (started == null || arrival == null || !arrival.isAfter(started)) {
      return ((flight['progress'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0).toDouble();
    }
    return (DateTime.now().difference(started).inMilliseconds /
        arrival.difference(started).inMilliseconds).clamp(0.0, 0.999).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final flight = _flight;
    final status = flight?['status']?.toString() ?? 'QUEUED';
    final moderationPending = flight?['moderationState']?.toString() == 'PENDING';
    final searching = flight?['searching'] == true || (status == 'QUEUED' && !moderationPending);
    final route = flight?['route'] is Map ? Map<String, dynamic>.from(flight!['route'] as Map) : null;
    final distance = (flight?['distanceKm'] as num?)?.toInt();
    final travelled = distance == null ? null : (distance * _progress).round();
    final destinationCode = route?['destinationCountry']?.toString();
    final destinationName = route?['destinationName']?.toString();
    final originName = route?['originName']?.toString();
    final matchingInfo = flight?['matchingInfo'] is Map
        ? Map<String, dynamic>.from(flight!['matchingInfo'] as Map)
        : null;
    final sameGroupProfiles = (matchingInfo?['sameGroupProfiles'] as num?)?.toInt() ?? 0;
    final eligibleRecipients = (matchingInfo?['eligibleRecipients'] as num?)?.toInt() ?? 0;
    final matchingDescription = matchingInfo == null
        ? 'O servidor está a procurar um destinatário elegível. A procura volta a ser tentada automaticamente.'
        : sameGroupProfiles == 0
            ? 'Ainda não há outra conta com perfil completo na tua faixa etária declarada. Para o teste com duas contas, ambas têm de declarar a mesma faixa etária.'
            : eligibleRecipients == 0
                ? 'Existem $sameGroupProfiles perfis na tua faixa etária, mas nenhum está disponível para receber agora. A segunda conta precisa de estar ativa, ter o perfil completo e aceitar aviões aleatórios.'
                : 'Há $eligibleRecipients copiloto(s) elegíveis para receber. O servidor está a tentar associar o teu avião agora e continuará a tentar automaticamente.';

    return ScreenFrame(
      title: 'O teu avião está a voar',
      action: IconButton(onPressed: _refresh, tooltip: PaperPlaneLocale.translate('Atualizar voo'), icon: const Icon(Icons.refresh_rounded, color: ppGoldBright)),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          const SizedBox(height: 5),
          PlaneText(
            _loading ? 'A contactar o servidor…' : moderationPending
                ? 'A preparar o teu avião'
                : searching ? 'À procura de alguém para receber a tua carta'
                : status == 'FLYING'
                    ? 'Em rota para ' + (destinationName?.trim().isNotEmpty == true ? destinationName! : _countryName(destinationCode))
                    : ['DELIVERED', 'READ', 'RESPONDED'].contains(status)
                        ? 'O avião chegou ao destino'
                        : status == 'CANCELLED' ? 'Voo cancelado'
                        : status == 'HELD_REVIEW' ? 'A preparar o teu avião' : 'Estado: ' + status,
            style: const TextStyle(color: ppGoldBright, fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: const SizedBox(height: 142, child: AnimatedSkyFlight()),
          ),
          const SizedBox(height: 10),
          GlassPanel(
            padding: const EdgeInsets.all(10),
            highlight: true,
            child: SizedBox(
              height: 340,
              child: AnimatedGlobeFlight(
                route: route,
                progress: _progress,
              ),
            ),
          ),
          if (route != null) ...[
            const SizedBox(height: 10),
            GlassPanel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const PlaneText('PARTIDA', style: TextStyle(color: Colors.white54, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1)),
                  const SizedBox(height: 4),
                  PlaneText(
                    _countryFlag(route['originCountry']?.toString()) + ' ' + (originName?.trim().isNotEmpty == true ? originName! : _countryName(route['originCountry']?.toString())),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                ])),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.flight_rounded, color: ppGoldBright, size: 22),
                ),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  const PlaneText('DESTINO LOCALIZADO', style: TextStyle(color: Color(0xFFFF8393), fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.7)),
                  const SizedBox(height: 4),
                  PlaneText(
                    _countryFlag(route['destinationCountry']?.toString()) + ' ' + (destinationName?.trim().isNotEmpty == true ? destinationName! : _countryName(route['destinationCountry']?.toString())),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                ])),
              ]),
            ),
          ],
          const SizedBox(height: 12),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(18), child: CircularProgressIndicator(color: ppGold)))
          else if (_error != null)
            GlassPanel(
              child: Column(children: [
                const Icon(Icons.cloud_off_outlined, color: Colors.orangeAccent, size: 30),
                const SizedBox(height: 8),
                PlaneText(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 10),
                OutlinedButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh), label: const PlaneText('Tentar novamente')),
              ]),
            )
          else if (moderationPending)
            GlassPanel(
              highlight: true,
              child: Column(children: [
                const Icon(Icons.shield_outlined, color: ppGoldBright, size: 34),
                const SizedBox(height: 8),
                const PlaneText('A tua carta está guardada em segurança.', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 7),
                const PlaneText('O serviço de segurança está a recuperar. O servidor vai tentar novamente automaticamente; não precisas de escrever outra mensagem nem repetir o envio.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.5)),
                const SizedBox(height: 10),
                const LinearProgressIndicator(color: ppGold, backgroundColor: Colors.white12),
              ]),
            )
          else if (searching)
            GlassPanel(
              highlight: true,
              child: Column(children: [
                const Icon(Icons.radar_rounded, color: ppGoldBright, size: 34),
                const SizedBox(height: 7),
                const PlaneText('O avião continua à procura de um destinatário elegível.', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                PlaneText(
                  matchingDescription,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.5),
                ),
                if (matchingInfo != null && eligibleRecipients > 0) ...[
                  const SizedBox(height: 8),
                  PlaneText(
                    '$eligibleRecipients destinatário(s) elegível(is) neste momento',
                    style: const TextStyle(color: ppGoldBright, fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ],
                if (matchingInfo != null && eligibleRecipients == 0) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => ChatHubScreen(
                            onExplore: () => Navigator.of(context).pop(),
                          ),
                        ));
                      },
                      icon: const Icon(Icons.group_add_rounded, size: 18),
                      label: const PlaneText('Convidar copilotos para o Paper Plane'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ppBlueLight,
                        side: BorderSide(color: ppBlueLight.withOpacity(0.42)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                const LinearProgressIndicator(color: ppGold, backgroundColor: Colors.white12),
              ]),
            )
          else if (['FLYING', 'DELIVERED', 'READ', 'RESPONDED'].contains(status))
            GlassPanel(
              child: Column(children: [
                Row(children: [
                  Expanded(child: _flightMetric('DISTÂNCIA PERCORRIDA', travelled == null ? '—' : travelled.toString() + ' km', Icons.route_rounded)),
                  Container(width: 1, height: 66, color: Colors.white24),
                  Expanded(child: _flightMetric('DISTÂNCIA TOTAL', distance == null ? '—' : distance.toString() + ' km', Icons.public_rounded)),
                ]),
                const SizedBox(height: 18),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(minHeight: 13, value: _progress, backgroundColor: Colors.white12, color: ppGoldBright),
                ),
                const SizedBox(height: 9),
                Row(children: [
                  PlaneText((_progress * 100).round().toString() + '% percorrido', style: const TextStyle(color: ppGoldBright, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  PlaneText(status == 'FLYING' ? 'Chegada em ' + _flightTimeLeft(flight?['estimatedArrivalAt']?.toString()) : 'Chegada confirmada', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ]),
              ]),
            ),
          const SizedBox(height: 10),
          if (route != null)
            GlassPanel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const PlaneText('Percurso do avião', style: TextStyle(color: ppGoldBright, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Row(children: [
                  PlaneText(_countryFlag(route['originCountry']?.toString()), style: const TextStyle(fontSize: 24)),
                  const SizedBox(width: 9),
                  Expanded(child: PlaneText(_countryName(route['originCountry']?.toString()))),
                  const Icon(Icons.flight_takeoff_rounded, color: ppGold),
                ]),
                const Padding(padding: EdgeInsets.symmetric(vertical: 7), child: Divider(color: Colors.white12)),
                Row(children: [
                  PlaneText(_countryFlag(route['destinationCountry']?.toString()), style: const TextStyle(fontSize: 24)),
                  const SizedBox(width: 9),
                  Expanded(child: PlaneText(_countryName(route['destinationCountry']?.toString()))),
                  const Icon(Icons.location_on_outlined, color: ppGold),
                ]),
              ]),
            ),
          if (status == 'HELD_REVIEW')
            const GlassPanel(child: PlaneText('A mensagem está retida para revisão de segurança. Não será entregue até a revisão terminar.', style: TextStyle(color: Colors.white70))),
          if (['DELIVERED', 'READ', 'RESPONDED'].contains(status))
            const GlassPanel(child: PlaneText('Entrega registada no servidor. O estado da carta será atualizado quando o destinatário a abrir ou responder.', style: TextStyle(color: Colors.white70))),
          const SizedBox(height: 14),
          const PlaneText('O globo mostra uma rota digital estimada entre os centros geográficos dos países. O avião acompanha o progresso guardado pelo servidor; não usa GPS nem representa a posição de uma aeronave física.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.45)),
          const SizedBox(height: 14),
          if (['QUEUED', 'FLYING'].contains(status))
            SoftButton(label: 'Cancelar voo', icon: Icons.cancel_outlined, onPressed: _cancelFlight),
          SoftButton(label: 'Eliminar do meu histórico', icon: Icons.delete_outline_rounded, onPressed: _deleteFlight),
          SoftButton(label: 'Voltar ao início', icon: Icons.home_outlined, onPressed: () => Navigator.popUntil(context, (route) => route.isFirst)),
        ],
      ),
    );
  }

  Widget _flightMetric(String label, String value, IconData icon) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: ppGoldBright),
      const SizedBox(height: 5),
      PlaneText(label, style: const TextStyle(color: Colors.white60, fontSize: 10)),
      PlaneText(value, style: const TextStyle(color: ppGoldBright, fontSize: 21, fontWeight: FontWeight.w800)),
    ]),
  );
}


class InboxPage extends StatefulWidget {
  const InboxPage({super.key});

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  List<Map<String, dynamic>> _received = [];
  List<Map<String, dynamic>> _sent = [];
  bool _loading = true;
  String? _error;

  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    _refresh();
    _syncTimer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      await PaperPlaneAuth.requireSignedInPilot();
      final results = await Future.wait([
        PaperPlaneApi.instance.getInbox(),
        PaperPlaneApi.instance.getSentPlanes(),
      ]);
      final received = (results[0]['items'] as List<dynamic>? ?? const [])
          .whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      final sent = (results[1]['items'] as List<dynamic>? ?? const [])
          .whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      if (!mounted) return;
      setState(() {
        _received = received;
        _sent = sent;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is PaperPlaneApiException ? error.message : 'Não foi possível carregar os aviões pela internet.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: ppGold,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 21, 20, 24),
        children: [
          const PlaneText('A tua caixa', style: TextStyle(fontSize: 29, fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          const PlaneText('Correio sincronizado com o servidor', style: TextStyle(color: Colors.white70)),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator(color: ppGold)),
            )
          else if (_error != null)
            GlassPanel(
              child: Column(children: [
                const Icon(Icons.cloud_off_outlined, color: Colors.orangeAccent, size: 32),
                const SizedBox(height: 8),
                PlaneText(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 10),
                OutlinedButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh), label: const PlaneText('Tentar novamente')),
              ]),
            )
          else ...[
            const SectionTitle('Recebidos'),
            if (_received.isEmpty)
              const GlassPanel(child: PlaneText('Ainda não recebeste aviões. Quando uma carta chegar, aparecerá aqui.', style: TextStyle(color: Colors.white70)))
            else
              for (final plane in _received) ...[
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(19),
                  onTap: () => ppPush(context, IncomingPlaneScreen(
                    airplaneId: plane['id']?.toString() ?? '',
                    countryCode: plane['sender_country_code']?.toString(),
                  )),
                  child: GlassPanel(
                    highlight: plane['status'] == 'DELIVERED',
                    child: Row(children: [
                      Container(
                        width: 52, height: 52,
                        decoration: BoxDecoration(color: ppBlue.withOpacity(0.35), borderRadius: BorderRadius.circular(15)),
                        child: const Icon(Icons.mark_email_unread_outlined, color: ppGoldBright, size: 28),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        PlaneText('Alguém em ' + _countryName(plane['sender_country_code']?.toString()), style: const TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        const PlaneText('Uma carta selada chegou até ti.', style: TextStyle(color: Colors.white70, fontSize: 12)),
                        const SizedBox(height: 4),
                        PlaneText(plane['status'] == 'READ' ? 'Já aberta' : 'Nova carta', style: const TextStyle(color: ppGold, fontSize: 11)),
                      ])),
                      const Icon(Icons.chevron_right, color: ppGold),
                    ]),
                  ),
                ),
              ],
            const SectionTitle('A sair'),
            if (_sent.isEmpty)
              const GlassPanel(child: PlaneText('Ainda não lançaste nenhum avião.', style: TextStyle(color: Colors.white70)))
            else
              for (final plane in _sent) ...[
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => ppPush(context, FlightScreen(airplaneId: plane['id'].toString())),
                  child: GlassPanel(
                    child: Row(children: [
                      const Icon(Icons.flight_takeoff_rounded, color: ppGoldBright, size: 28),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        PlaneText(
                          plane['status'] == 'QUEUED'
                              ? 'À procura de destinatário'
                              : plane['status'] == 'FLYING'
                                  ? 'Em voo · ' + (plane['flight_distance_km']?.toString() ?? 'a calcular') + ' km'
                                  : plane['status']?.toString() ?? 'Estado desconhecido',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        PlaneText('Lançado ' + (plane['created_at']?.toString() ?? ''), style: const TextStyle(color: Colors.white54, fontSize: 11)),
                      ])),
                      const Icon(Icons.chevron_right, color: ppGold),
                    ]),
                  ),
                ),
              ],
          ],
          const SizedBox(height: 12),
          const PlaneText('Puxa para baixo para sincronizar os aviões e os seus estados.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
        ],
      ),
    );
  }
}

class IncomingPlaneScreen extends StatefulWidget {
  const IncomingPlaneScreen({super.key, required this.airplaneId, this.countryCode});
  final String airplaneId;
  final String? countryCode;

  @override
  State<IncomingPlaneScreen> createState() => _IncomingPlaneScreenState();
}

class _IncomingPlaneScreenState extends State<IncomingPlaneScreen>
    with SingleTickerProviderStateMixin {
  bool _busy = false;
  late final AnimationController _scene = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void dispose() {
    _scene.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    setState(() => _busy = true);
    try {
      final result = await PaperPlaneApi.instance.openIncomingPlane(widget.airplaneId);
      final plane = result['airplane'] as Map<String, dynamic>?;
      if (!mounted) return;
      if (plane == null) throw const PaperPlaneApiException('NOT_FOUND', 'Esta carta já não está disponível.');
      ppPush(context, ArrivalExperienceScreen(airplane: plane));
    } catch (error) {
      if (!mounted) return;
      final message = error is PaperPlaneApiException ? error.message : 'Não foi possível abrir a carta.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _release() async {
    setState(() => _busy = true);
    try {
      await PaperPlaneApi.instance.releasePlane(widget.airplaneId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: PlaneText('O avião foi libertado.')));
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      final message = error is PaperPlaneApiException ? error.message : 'Não foi possível libertar este avião.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteReceivedPlane() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF172844),
        title: const PlaneText('Eliminar este avião?'),
        content: const PlaneText('A carta será removida apenas da tua Caixa.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const PlaneText('Manter')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB94E64)),
            child: const PlaneText('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await PaperPlaneApi.instance.deleteAirplane(widget.airplaneId);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: PlaneText(error is PaperPlaneApiException ? error.message : 'Não foi possível eliminar este avião.'),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reportOrBlock({required bool block}) async {
    if (!block) {
      await showReportDialog(context, widget.airplaneId);
      return;
    }
    setState(() => _busy = true);
    try {
      await PaperPlaneApi.instance.blockSenderOfPlane(widget.airplaneId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: PlaneText('Remetente bloqueado. Não receberás novas correspondências desta conta.')));
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      final message = error is PaperPlaneApiException ? error.message : 'Não foi possível bloquear este remetente.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      title: 'Avião recebido',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
        child: Column(children: [
          const Spacer(),
          AnimatedBuilder(
            animation: _scene,
            builder: (_, __) => SizedBox(
              height: 300,
              width: double.infinity,
              child: CustomPaint(
                painter: _IncomingPlanePainter(progress: _scene.value),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const PlaneText('Recebeste um novo avião', textAlign: TextAlign.center, style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          PlaneText('De: Alguém em ' + _countryName(widget.countryCode) + ' ' + _countryFlag(widget.countryCode), style: const TextStyle(color: ppGoldBright, fontSize: 16)),
          const SizedBox(height: 22),
          const GlassPanel(child: Row(children: [
            Icon(Icons.lock_outline_rounded, color: ppGold, size: 31),
            SizedBox(width: 13),
            Expanded(child: PlaneText('Mensagem selada · Abre quando estiveres pronto.', style: TextStyle(color: Colors.white70))),
          ])),
          const Spacer(),
          GoldButton(label: _busy ? 'A abrir…' : 'Abrir devagar', icon: Icons.mail_outline, onPressed: _busy ? () {} : _open),
          const SizedBox(height: 12),
          SoftButton(label: 'Libertar avião', icon: Icons.airplanemode_active_rounded, onPressed: _busy ? () {} : _release),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _busy ? null : _deleteReceivedPlane,
            icon: const Icon(Icons.delete_outline_rounded, color: Colors.white54),
            label: const PlaneText('Eliminar da minha Caixa', style: TextStyle(color: Colors.white54)),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            TextButton.icon(onPressed: _busy ? null : () => _reportOrBlock(block: false), icon: const Icon(Icons.flag_outlined, color: Colors.white54), label: const PlaneText('Denunciar', style: TextStyle(color: Colors.white54))),
            TextButton.icon(onPressed: _busy ? null : () => _reportOrBlock(block: true), icon: const Icon(Icons.block_rounded, color: Colors.white54), label: const PlaneText('Bloquear', style: TextStyle(color: Colors.white54))),
          ]),
        ]),
      ),
    );
  }
}


class _IncomingPlanePainter extends CustomPainter {
  const _IncomingPlanePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, const Radius.circular(24)),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.15),
          radius: 0.95,
          colors: [Color(0xFF153C68), Color(0xFF091A31), Color(0xFF040B17)],
        ).createShader(bounds),
    );

    final random = math.Random(37);
    for (var i = 0; i < 62; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final twinkle = 0.22 + 0.55 * (0.5 + 0.5 * math.sin(progress * math.pi * 2 + i));
      canvas.drawCircle(
        Offset(x, y),
        0.45 + random.nextDouble() * 1.15,
        Paint()..color = (i % 8 == 0 ? ppGoldBright : Colors.white).withOpacity(twinkle),
      );
    }

    // Golden arrival stream and drifting confetti.
    final trail = Path()
      ..moveTo(size.width * 0.18, size.height * 0.39)
      ..cubicTo(
        size.width * 0.34,
        size.height * 0.04,
        size.width * 0.58,
        size.height * 0.34,
        size.width * 0.56,
        size.height * 0.48,
      );
    canvas.drawPath(
      trail,
      Paint()
        ..color = ppGold.withOpacity(0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawPath(
      trail,
      Paint()
        ..color = ppGoldBright.withOpacity(0.78)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );

    for (var i = 0; i < 24; i++) {
      final x = (i * 0.61803398875 % 1) * size.width;
      final y = ((i * 0.371 + progress * 0.52) % 1) * size.height;
      final rotation = progress * math.pi * 2 + i;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rotation);
      final confetti = Rect.fromCenter(
        center: Offset.zero,
        width: 2.2 + (i % 3),
        height: 6 + (i % 4) * 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(confetti, const Radius.circular(1)),
        Paint()..color = (i.isEven ? ppGoldBright : const Color(0xFF9CCBFF)).withOpacity(0.36),
      );
      canvas.restore();
    }

    // Sealed envelope, with a softly lit paper surface.
    final envelope = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.70),
      width: size.width * 0.72,
      height: size.height * 0.37,
    );
    final shadowRect = envelope.inflate(5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(shadowRect, const Radius.circular(16)),
      Paint()
        ..color = ppGold.withOpacity(0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(envelope, const Radius.circular(13)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFDF6), Color(0xFFE6E0D3), Color(0xFFCFC7B7)],
        ).createShader(envelope),
    );

    final leftFold = Path()
      ..moveTo(envelope.left, envelope.top + 2)
      ..lineTo(envelope.center.dx, envelope.center.dy + 12)
      ..lineTo(envelope.left, envelope.bottom - 2)
      ..close();
    final rightFold = Path()
      ..moveTo(envelope.right, envelope.top + 2)
      ..lineTo(envelope.center.dx, envelope.center.dy + 12)
      ..lineTo(envelope.right, envelope.bottom - 2)
      ..close();
    final lowerFold = Path()
      ..moveTo(envelope.left + 2, envelope.bottom - 2)
      ..lineTo(envelope.center.dx, envelope.center.dy - 2)
      ..lineTo(envelope.right - 2, envelope.bottom - 2)
      ..close();
    final flap = Path()
      ..moveTo(envelope.left + 2, envelope.top + 3)
      ..lineTo(envelope.center.dx, envelope.center.dy + 19)
      ..lineTo(envelope.right - 2, envelope.top + 3)
      ..close();

    canvas.drawPath(leftFold, Paint()..color = const Color(0xFFD7D0C2).withOpacity(0.78));
    canvas.drawPath(rightFold, Paint()..color = const Color(0xFFEAE5D9).withOpacity(0.9));
    canvas.drawPath(lowerFold, Paint()..color = const Color(0xFFF6F1E6).withOpacity(0.9));
    canvas.drawPath(
      flap,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFEF8), Color(0xFFE7E0D1)],
        ).createShader(envelope),
    );
    canvas.drawPath(
      flap,
      Paint()
        ..color = const Color(0xFFB8AD98).withOpacity(0.58)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    final seal = Offset(envelope.center.dx, envelope.center.dy + 16);
    canvas.drawCircle(
      seal,
      19,
      Paint()
        ..color = ppGold.withOpacity(0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawCircle(
      seal,
      14,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFE9A5), Color(0xFFB87926), Color(0xFF70451D)],
        ).createShader(Rect.fromCircle(center: seal, radius: 14)),
    );
    canvas.drawCircle(
      seal,
      14,
      Paint()
        ..color = const Color(0xFFB8F1FF).withOpacity(0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(seal.translate(-4, -4), 3, Paint()..color = Colors.white.withOpacity(0.35));

    // The paper plane gently hovers above the envelope.
    final bob = math.sin(progress * math.pi * 2) * 5;
    final planeCenter = Offset(size.width * 0.57, size.height * 0.32 + bob);
    canvas.drawCircle(
      planeCenter,
      33,
      Paint()
        ..color = ppGold.withOpacity(0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 19),
    );
    canvas.save();
    canvas.translate(planeCenter.dx, planeCenter.dy);
    canvas.rotate(-0.16 + math.sin(progress * math.pi * 2) * 0.025);
    final plane = Path()
      ..moveTo(0, -36)
      ..lineTo(42, 18)
      ..lineTo(4, 8)
      ..lineTo(-13, 31)
      ..lineTo(-8, 3)
      ..lineTo(-31, 14)
      ..close();
    final fold = Path()
      ..moveTo(-8, 3)
      ..lineTo(0, -36)
      ..lineTo(4, 8)
      ..close();
    canvas.drawPath(
      plane,
      Paint()
        ..color = ppGold.withOpacity(0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawPath(
      plane,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFEF8), Color(0xFFD8D1C5)],
        ).createShader(const Rect.fromLTWH(-32, -36, 75, 70)),
    );
    canvas.drawPath(fold, Paint()..color = const Color(0xFFB6AD9D).withOpacity(0.8));
    canvas.drawPath(
      plane,
      Paint()
        ..color = ppGoldBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _IncomingPlanePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class ArrivalExperienceScreen extends StatefulWidget {
  const ArrivalExperienceScreen({super.key, required this.airplane});
  final Map<String, dynamic> airplane;

  @override
  State<ArrivalExperienceScreen> createState() => _ArrivalExperienceScreenState();
}

class _ArrivalExperienceScreenState extends State<ArrivalExperienceScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _arrival = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..forward();

  @override
  void dispose() {
    _arrival.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      title: 'O avião chegou',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 25),
        child: Column(children: [
          const SizedBox(height: 8),
          const PlaneText('Uma carta encontrou o caminho até ti.', textAlign: TextAlign.center, style: TextStyle(color: ppGoldBright, fontWeight: FontWeight.w700, fontSize: 17)),
          const SizedBox(height: 14),
          Expanded(
            child: AnimatedBuilder(
              animation: _arrival,
              builder: (_, __) => CustomPaint(
                painter: _HouseArrivalPainter(progress: _arrival.value),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const PlaneText('O avião pousou à tua porta.', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900), textAlign: TextAlign.center),
          const SizedBox(height: 7),
          const PlaneText('Abre a tua carta e descobre quem te encontrou no mundo.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 20),
          AnimatedBuilder(
            animation: _arrival,
            builder: (_, __) => AnimatedOpacity(
              opacity: _arrival.value >= 0.78 ? 1 : 0.35,
              duration: const Duration(milliseconds: 260),
              child: GoldButton(
                label: _arrival.value >= 0.78 ? 'Abrir carta' : 'O avião está a aterrar…',
                icon: Icons.mark_email_read_outlined,
                onPressed: _arrival.value < 0.78
                    ? () {}
                    : () => ppPush(context, LetterScreen(airplane: widget.airplane)),
                height: 62,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _HouseArrivalPainter extends CustomPainter {
  const _HouseArrivalPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, const Radius.circular(22)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF07162B), Color(0xFF0A213D), Color(0xFF030914)],
        ).createShader(bounds),
    );

    final random = math.Random(77);
    for (var i = 0; i < 95; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height * 0.78;
      final radius = 0.35 + random.nextDouble() * 1.2;
      final shimmer = 0.25 + 0.5 * (0.5 + 0.5 * math.sin(progress * math.pi * 2 + i));
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = (i % 7 == 0 ? ppGoldBright : Colors.white).withOpacity(shimmer),
      );
    }

    // Distant mountain and Japanese garden silhouettes.
    final mountain = Path()
      ..moveTo(0, size.height * 0.65)
      ..lineTo(size.width * 0.23, size.height * 0.49)
      ..lineTo(size.width * 0.31, size.height * 0.57)
      ..lineTo(size.width * 0.45, size.height * 0.38)
      ..lineTo(size.width * 0.58, size.height * 0.58)
      ..lineTo(size.width * 0.75, size.height * 0.46)
      ..lineTo(size.width, size.height * 0.62)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(mountain, Paint()..color = const Color(0xFF12243C).withOpacity(0.88));

    final torii = Path()
      ..moveTo(size.width * 0.68, size.height * 0.55)
      ..lineTo(size.width * 0.68, size.height * 0.76)
      ..lineTo(size.width * 0.705, size.height * 0.76)
      ..lineTo(size.width * 0.705, size.height * 0.58)
      ..lineTo(size.width * 0.88, size.height * 0.58)
      ..lineTo(size.width * 0.88, size.height * 0.76)
      ..lineTo(size.width * 0.91, size.height * 0.76)
      ..lineTo(size.width * 0.91, size.height * 0.55)
      ..lineTo(size.width * 0.68, size.height * 0.55)
      ..close();
    canvas.drawPath(torii, Paint()..color = const Color(0xFF090F1D));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.65, size.height * 0.53, size.width * 0.29, 7),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF111927),
    );

    // A ribbon of light leads from the plane into the mailbox.
    final landing = (progress - 0.2).clamp(0.0, 1.0);
    final trail = Path()
      ..moveTo(size.width * 0.55, size.height * (0.18 + landing * 0.08))
      ..cubicTo(
        size.width * 0.34, size.height * 0.38,
        size.width * 0.73, size.height * 0.52,
        size.width * 0.52, size.height * 0.71,
      );
    canvas.drawPath(
      trail,
      Paint()
        ..color = ppGold.withOpacity(0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15),
    );
    canvas.drawPath(
      trail,
      Paint()
        ..color = ppGoldBright.withOpacity(0.82)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round,
    );
    for (var i = 0; i < 34; i++) {
      final t = ((i / 34) + progress * 0.28) % 1.0;
      final point = Offset(
        size.width * (0.55 - 0.03 * t + 0.09 * math.sin(t * math.pi * 2)),
        size.height * (0.18 + t * 0.53),
      );
      canvas.drawCircle(
        point,
        3.4,
        Paint()
          ..color = ppGold.withOpacity(0.32)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
      canvas.drawCircle(point, 0.8 + (i % 3) * 0.25, Paint()..color = ppGoldBright.withOpacity(0.86));
    }

    // Deep blue mailbox, inspired by the illuminated Japanese postbox in the reference.
    final post = Rect.fromLTWH(size.width * 0.47, size.height * 0.82, size.width * 0.11, size.height * 0.16);
    canvas.drawRRect(
      RRect.fromRectAndRadius(post, const Radius.circular(6)),
      Paint()..shader = const LinearGradient(
        colors: [Color(0xFF203E63), Color(0xFF0B1A30)],
      ).createShader(post),
    );
    final box = Rect.fromCenter(
      center: Offset(size.width * 0.52, size.height * 0.72),
      width: size.width * 0.52,
      height: size.height * 0.33,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box.inflate(9), const Radius.circular(23)),
      Paint()
        ..color = const Color(0xFFFFC96D).withOpacity(0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
    );
    final shell = RRect.fromRectAndRadius(box, const Radius.circular(22));
    canvas.drawRRect(
      shell,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF315A84), Color(0xFF102B4B), Color(0xFF07172C)],
        ).createShader(box),
    );
    canvas.drawRRect(
      shell,
      Paint()
        ..color = const Color(0xFF7DB6E8).withOpacity(0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    final roof = RRect.fromRectAndRadius(
      Rect.fromLTWH(box.left + 9, box.top + 4, box.width - 18, 24),
      const Radius.circular(14),
    );
    canvas.drawRRect(roof, Paint()..color = const Color(0xFF456C91));
    canvas.drawRRect(
      roof,
      Paint()
        ..color = const Color(0xFF8AB9DE).withOpacity(0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    final slot = RRect.fromRectAndRadius(
      Rect.fromLTWH(box.left + 17, box.top + 39, box.width - 34, 37),
      const Radius.circular(7),
    );
    canvas.drawRRect(
      slot.inflate(7),
      Paint()
        ..color = ppGold.withOpacity(0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawRRect(
      slot,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFE8AE), Color(0xFFC48B39), Color(0xFF52391F)],
        ).createShader(slot.outerRect),
    );
    canvas.drawRRect(
      slot,
      Paint()
        ..color = const Color(0xFFFFE8A8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15,
    );

    final front = Rect.fromLTWH(box.left + 16, box.top + 87, box.width - 32, box.height - 98);
    canvas.drawRRect(
      RRect.fromRectAndRadius(front, const Radius.circular(8)),
      Paint()..color = const Color(0xFF0A203A).withOpacity(0.95),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(front, const Radius.circular(8)),
      Paint()
        ..color = ppGold.withOpacity(0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    final glyph = TextPainter(
      text: const TextSpan(
        text: '✈',
        style: TextStyle(color: ppGoldBright, fontSize: 25, fontWeight: FontWeight.w900),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    glyph.paint(canvas, Offset(box.center.dx - glyph.width / 2, front.center.dy - glyph.height / 2));

    // The plane descends gently, keeping the landing sequence alive.
    final planeY = size.height * (0.27 + 0.23 * landing);
    final planeX = size.width * (0.57 - 0.07 * landing);
    final bob = math.sin(progress * math.pi * 2) * 3;
    canvas.save();
    canvas.translate(planeX, planeY + bob);
    canvas.rotate(0.12 + landing * 0.22);
    final plane = Path()
      ..moveTo(0, -32)
      ..lineTo(38, 20)
      ..lineTo(3, 10)
      ..lineTo(-12, 30)
      ..lineTo(-8, 4)
      ..lineTo(-30, 15)
      ..close();
    final fold = Path()
      ..moveTo(-8, 4)
      ..lineTo(0, -32)
      ..lineTo(3, 10)
      ..close();
    canvas.drawPath(
      plane,
      Paint()
        ..color = ppGold.withOpacity(0.38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawPath(
      plane,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFEF7), Color(0xFFF1E9D9), Color(0xFFD1C7B3)],
        ).createShader(const Rect.fromLTWH(-31, -32, 70, 63)),
    );
    canvas.drawPath(fold, Paint()..color = const Color(0xFFB7A98D).withOpacity(0.76));
    canvas.drawPath(
      plane,
      Paint()
        ..color = ppGoldBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HouseArrivalPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class LetterScreen extends StatefulWidget {
  const LetterScreen({super.key, required this.airplane});
  final Map<String, dynamic> airplane;

  @override
  State<LetterScreen> createState() => _LetterScreenState();
}

class _LetterScreenState extends State<LetterScreen> {
  final TextEditingController _reply = TextEditingController();
  bool _busy = false;
  bool _hearted = false;

  @override
  void initState() {
    super.initState();
    final savedHeart = widget.airplane['hearted_by_me'];
    _hearted = savedHeart == 1 || savedHeart == true;
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _sendReply() async {
    final message = _reply.text.trim();
    if (message.isEmpty) return;
    setState(() => _busy = true);
    try {
      final profile = await PaperPlaneApi.instance.getProfile();
      final pilot = profile['pilot'] as Map<String, dynamic>? ?? const {};
      final language = pilot['preferred_language']?.toString() ?? pilot['language']?.toString() ?? 'pt';
      final result = await PaperPlaneApi.instance.replyToPlane(
        widget.airplane['id'].toString(),
        message: message,
        language: language,
        allowReply: true,
      );
      final plane = result['airplane'] as Map<String, dynamic>? ?? const {};
      final id = plane['id']?.toString();
      if (!mounted) return;
      if (id == null || id.isEmpty) throw const PaperPlaneApiException('REPLY_NOT_CREATED', 'A resposta não foi criada.');
      ppPush(context, FlightScreen(airplaneId: id));
    } catch (error) {
      if (!mounted) return;
      final message = error is PaperPlaneApiException ? error.message : 'Não foi possível enviar a resposta.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendHeart() async {
    if (_hearted || _busy) return;
    setState(() => _busy = true);
    try {
      await PaperPlaneApi.instance.sendHeart(widget.airplane['id'].toString());
      if (!mounted) return;
      setState(() => _hearted = true);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: PlaneText('Coração enviado.')));
    } catch (error) {
      if (!mounted) return;
      final message = error is PaperPlaneApiException ? error.message : 'Não foi possível enviar o coração.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report() async {
    await showReportDialog(context, widget.airplane['id'].toString());
  }

  @override
  Widget build(BuildContext context) {
    final country = widget.airplane['sender_country_code']?.toString();
    final originalMessage = widget.airplane['message_text']?.toString() ?? '';
    final translatedMessage = widget.airplane['translated_text']?.toString();
    final message = translatedMessage?.isNotEmpty == true ? translatedMessage! : originalMessage;
    final replyValue = widget.airplane['allow_reply'];
    final allowReply = replyValue == 1 || replyValue == true;
    return ScreenFrame(
      title: 'Mensagem',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(19, 10, 19, 25),
        children: [
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
            decoration: BoxDecoration(
              color: ppPaper,
              borderRadius: BorderRadius.circular(9),
              boxShadow: [BoxShadow(color: ppGold.withOpacity(0.16), blurRadius: 19)],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              PlaneText('De: Alguém em ' + _countryName(country) + ' ' + _countryFlag(country), style: const TextStyle(color: Color(0xFF82745A), fontSize: 13)),
              const SizedBox(height: 24),
              if (translatedMessage?.isNotEmpty == true)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Row(children: [
                    Icon(Icons.translate_rounded, size: 15, color: Color(0xFF82745A)),
                    SizedBox(width: 6),
                    PlaneText('TRADUÇÃO AUTOMÁTICA · CLOUDFLARE AI',
                        style: TextStyle(color: Color(0xFF82745A), fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                  ]),
                ),
              PlaneText(message, style: const TextStyle(color: ppInk, fontSize: 22, height: 1.6, fontStyle: FontStyle.italic)),
              if (translatedMessage?.isNotEmpty == true) ...[
                const SizedBox(height: 12),
                Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: EdgeInsets.zero,
                    iconColor: const Color(0xFF82745A),
                    collapsedIconColor: const Color(0xFF82745A),
                    title: const PlaneText('Ver mensagem original', style: TextStyle(color: Color(0xFF82745A), fontSize: 12, fontWeight: FontWeight.w700)),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: PlaneText(originalMessage, style: const TextStyle(color: ppInk, fontSize: 16, height: 1.5)),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              PlaneText('Recebido · ' + (widget.airplane['delivered_at']?.toString() ?? ''), style: const TextStyle(color: Color(0xFF82745A), fontSize: 11)),
            ]),
          ),
          const SizedBox(height: 18),
          if (allowReply) ...[
            const SectionTitle('Responder com outro avião'),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFF142541), borderRadius: BorderRadius.circular(18), border: Border.all(color: ppGold.withOpacity(0.28))),
              child: TextField(
                controller: _reply,
                maxLength: 200,
                maxLines: 4,
                minLines: 3,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(hintText: PaperPlaneLocale.translate('Escreve uma resposta gentil…'), border: InputBorder.none, counterStyle: TextStyle(color: Colors.white54)),
              ),
            ),
            const SizedBox(height: 12),
            GoldButton(label: _busy ? 'A enviar…' : 'Responder com avião', icon: Icons.send_rounded, onPressed: _busy ? () {} : _sendReply),
            const SizedBox(height: 8),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.local_fire_department_rounded, color: ppGoldBright, size: 17),
                SizedBox(width: 7),
                Expanded(
                  child: PlaneText(
                    'Quando a resposta passar na segurança, a Chama acende e a conversa abre automaticamente.',
                    style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ] else
            const GlassPanel(child: PlaneText('O remetente desativou as respostas para esta carta.', style: TextStyle(color: Colors.white70))),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 1, end: _hearted ? 1.035 : 1),
            duration: const Duration(milliseconds: 360),
            curve: Curves.elasticOut,
            builder: (context, scale, child) => Transform.scale(
              scale: scale,
              child: child,
            ),
            child: SoftButton(
              label: _hearted ? 'Coração enviado' : 'Enviar coração',
              icon: _hearted ? Icons.favorite : Icons.favorite_border,
              onPressed: _busy || _hearted ? null : () { _sendHeart(); },
            ),
          ),
          const SizedBox(height: 8),
          Center(child: TextButton.icon(onPressed: _report, icon: const Icon(Icons.shield_outlined, color: Colors.white54), label: const PlaneText('Denunciar mensagem', style: TextStyle(color: Colors.white54)))),
        ],
      ),
    );
  }
}


class OpenSkyPage extends StatefulWidget {
  const OpenSkyPage({super.key});

  @override
  State<OpenSkyPage> createState() => _OpenSkyPageState();
}

class _OpenSkyPageState extends State<OpenSkyPage> {
  List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _atlasRoutes = [];
  bool _loading = true;
  String? _error;
  String? _selectedCountry;
  String _feedMode = 'FOR_YOU';
  final Set<String> _likingIds = <String>{};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      await PaperPlaneAuth.requireSignedInPilot();
      final results = await Future.wait([
        PaperPlaneApi.instance.getOpenSky(country: _selectedCountry, feed: _feedMode),
        PaperPlaneApi.instance.getSkyAtlas(),
      ]);
      final result = results[0];
      final atlas = results[1];
      final messages = (result['items'] as List<dynamic>? ?? const [])
          .whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      final routes = (atlas['routes'] as List<dynamic>? ?? const [])
          .whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      if (!mounted) return;
      setState(() { _messages = messages; _atlasRoutes = routes; _loading = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is PaperPlaneApiException ? error.message : 'Não foi possível contactar o Open Sky.';
      });
    }
  }

  Future<void> _like(String id) async {
    if (!_likingIds.add(id)) return;
    setState(() {});
    try {
      await PaperPlaneApi.instance.likeOpenSkyMessage(id);
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      final message = error is PaperPlaneApiException ? error.message : 'Não foi possível actualizar a reação.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(message)));
    } finally {
      _likingIds.remove(id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _showReplies(String id) async {
    try {
      final result = await PaperPlaneApi.instance.getPublicReplies(id);
      final items = (result['items'] as List<dynamic>? ?? const [])
          .whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      if (!mounted) return;
      final controller = TextEditingController();
      var page = 0;
      var hasMore = result['hasMore'] == true;
      var loadingMore = false;
      String? loadError;
      var sending = false;
      String? submitError;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFF071326),
        showDragHandle: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, setSheetState) => SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.82,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                17, 7, 17, MediaQuery.of(sheetContext).viewInsets.bottom + 15,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    const Icon(Icons.forum_rounded, color: ppBlueLight, size: 21),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: PlaneText('Conversas deste avião', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: ppBlue.withOpacity(0.20),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: ppBlueLight.withOpacity(0.2)),
                      ),
                      child: PlaneText('${items.length}', style: const TextStyle(color: ppBlueLight, fontSize: 11, fontWeight: FontWeight.w900)),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Expanded(
                    child: items.isEmpty
                        ? const Center(
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.flight_rounded, color: ppBlueLight, size: 36),
                              SizedBox(height: 9),
                              PlaneText('Ainda não há respostas.', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                              SizedBox(height: 4),
                              PlaneText('Sê a primeira pessoa a responder a este avião.', style: TextStyle(color: Colors.white54, fontSize: 11)),
                            ]),
                          )
                        : ListView.builder(
                            itemCount: items.length + (hasMore ? 1 : 0),
                            padding: const EdgeInsets.only(bottom: 12),
                            itemBuilder: (context, index) {
                              if (index == items.length) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  child: Column(children: [
                                    if (loadError != null)
                                      PlaneText(loadError!, style: const TextStyle(color: Color(0xFFFFA7A7), fontSize: 10)),
                                    TextButton.icon(
                                      onPressed: loadingMore ? null : () async {
                                        setSheetState(() { loadingMore = true; loadError = null; });
                                        try {
                                          final nextPage = await PaperPlaneApi.instance.getPublicReplies(id, page: page + 1);
                                          final older = (nextPage['items'] as List<dynamic>? ?? const [])
                                              .whereType<Map>().map((entry) => Map<String, dynamic>.from(entry)).toList();
                                          if (!sheetContext.mounted) return;
                                          setSheetState(() {
                                            items.addAll(older);
                                            page += 1;
                                            hasMore = nextPage['hasMore'] == true;
                                            loadingMore = false;
                                          });
                                        } catch (error) {
                                          if (!sheetContext.mounted) return;
                                          setSheetState(() {
                                            loadingMore = false;
                                            loadError = error is PaperPlaneApiException
                                                ? error.message
                                                : 'Não foi possível carregar mais respostas.';
                                          });
                                        }
                                      },
                                      icon: loadingMore
                                          ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: ppBlueLight))
                                          : const Icon(Icons.expand_more_rounded, size: 17),
                                      label: PlaneText(loadingMore ? 'A carregar…' : 'Carregar mais respostas'),
                                    ),
                                  ]),
                                );
                              }
                              final item = items[index];
                              final name = item['pilot_name']?.toString() ?? 'Copiloto';
                              final handle = item['pilot_handle']?.toString();
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 9),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    PilotAvatar(fallbackLabel: name, imageUrl: item['avatar_url']?.toString(), size: 36),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.all(11),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10213A),
                                          borderRadius: BorderRadius.circular(15),
                                          border: Border.all(color: const Color(0x3348BDF5)),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(children: [
                                              Expanded(
                                                child: PlaneText(name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                                              ),
                                              if (handle != null && handle.isNotEmpty)
                                                PlaneText('@$handle', style: const TextStyle(color: ppBlueLight, fontSize: 9)),
                                            ]),
                                            const SizedBox(height: 5),
                                            PlaneText(item['message_text']?.toString() ?? '', style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4)),
                                            const SizedBox(height: 5),
                                            PlaneText(_timeAgo(item['created_at']?.toString()), style: const TextStyle(color: Colors.white38, fontSize: 9)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  if (submitError != null) ...[
                    const SizedBox(height: 5),
                    PlaneText(submitError!, style: const TextStyle(color: Color(0xFFFFA7A7), fontSize: 11)),
                  ],
                  TextField(
                    controller: controller,
                    maxLength: 200,
                    maxLines: 2,
                    minLines: 1,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: PaperPlaneLocale.translate('Escreve uma resposta…'),
                      hintStyle: const TextStyle(color: Colors.white38),
                      filled: true,
                      fillColor: const Color(0xFF0B1A30),
                      counterStyle: const TextStyle(color: Colors.white38, fontSize: 9),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: ppBlueLight.withOpacity(0.22))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: ppBlueLight.withOpacity(0.22))),
                    ),
                  ),
                  const SizedBox(height: 7),
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: sending ? null : () async {
                        final text = controller.text.trim();
                        if (text.isEmpty) return;
                        setSheetState(() { sending = true; submitError = null; });
                        try {
                          final response = await PaperPlaneApi.instance.addPublicReply(id, text);
                          if (sheetContext.mounted) Navigator.pop(sheetContext);
                          if (mounted) {
                            final status = response['status']?.toString();
                            final notice = status == 'PUBLISHED'
                                ? 'A tua resposta já está publicada no Open Sky.'
                                : 'A tua resposta foi recebida e aguarda revisão de segurança.';
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(notice)));
                            _refresh();
                          }
                        } catch (error) {
                          setSheetState(() {
                            sending = false;
                            submitError = error is PaperPlaneApiException
                                ? error.message
                                : 'Não foi possível enviar a resposta. Tenta novamente.';
                          });
                        }
                      },
                      icon: sending
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.send_rounded, size: 17),
                      label: PlaneText(sending ? 'A enviar resposta…' : 'Enviar resposta'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1677F8),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      controller.dispose();
    } catch (error) {
      if (!mounted) return;
      final message = error is PaperPlaneApiException ? error.message : 'Não foi possível carregar as respostas.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(message)));
    }
  }

  String _skyCountryName(String? code) {
    const names = {
      'MZ': 'Moçambique', 'BR': 'Brasil', 'PT': 'Portugal',
      'JP': 'Japão', 'IN': 'Índia', 'ZA': 'África do Sul', 'AO': 'Angola',
    };
    return names[code?.toUpperCase()] ?? (code ?? 'Mundo');
  }

  String _timeAgo(String? value) {
    final date = DateTime.tryParse(value ?? '');
    if (date == null) return '';
    final difference = DateTime.now().difference(date.toLocal());
    if (difference.inMinutes < 1) return 'agora';
    if (difference.inMinutes < 60) return '${difference.inMinutes} min';
    if (difference.inHours < 24) return '${difference.inHours} h';
    if (difference.inDays < 7) return '${difference.inDays} d';
    return '${date.toLocal().day.toString().padLeft(2, '0')}/${date.toLocal().month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: ppGold,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(18, 15, 18, 26),
        children: [
          Row(children: [
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              PlaneText('Explorar', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: -0.7)),
              SizedBox(height: 3),
              PlaneText('Descobre mensagens, ideias e culturas de todo o mundo.', style: TextStyle(color: Colors.white60, fontSize: 12)),
            ])),
            IconButton(
              tooltip: PaperPlaneLocale.translate('Caixa de entrada'),
              onPressed: () => ppPush(context, const InboxPage()),
              icon: const Icon(Icons.mark_email_unread_outlined, color: ppBlueLight),
            ),
            IconButton(
              tooltip: PaperPlaneLocale.translate('Perfil'),
              onPressed: () => ppPush(context, const ProfilePage()),
              icon: const Icon(Icons.account_circle_outlined, color: ppBlueLight),
            ),
          ]),
          const SizedBox(height: 14),
          Container(
            height: 204,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0B2D62), Color(0xFF101F4A), Color(0xFF211343)],
              ),
              border: Border.all(color: ppBlueLight.withOpacity(0.30)),
              boxShadow: [BoxShadow(color: ppBlue.withOpacity(0.20), blurRadius: 22, offset: const Offset(0, 8))],
            ),
            child: Stack(children: [
              Positioned(
                right: -18,
                top: -6,
                width: 230,
                height: 210,
                child: IgnorePointer(child: AnimatedFleetGlobe(routes: _atlasRoutes)),
              ),
              Positioned(
                left: 17,
                top: 17,
                bottom: 15,
                right: 125,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const PlaneText('SEND  ·  CONNECT  ·  DISCOVER', style: TextStyle(color: ppBlueLight, fontSize: 8, letterSpacing: 1.2, fontWeight: FontWeight.w900)),
                  const Spacer(),
                  const PlaneText('O mundo\nà distância\nde um avião.', style: TextStyle(color: Colors.white, fontSize: 22, height: 1.0, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 7),
                  const PlaneText('Partilha uma ideia e descobre pessoas em todo o mundo.', style: TextStyle(color: Colors.white70, fontSize: 9, height: 1.35)),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 34,
                    child: FilledButton.icon(
                      onPressed: () => ppPush(context, const WritePlaneScreen()),
                      icon: const Icon(Icons.send_rounded, size: 13),
                      label: const PlaneText('Enviar avião', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1677F8),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                    ),
                  ),
                ]),
              ),
              Positioned(
                right: 13,
                bottom: 12,
                child: InkWell(
                  onTap: () => ppPush(context, const SkyAtlasScreen()),
                  borderRadius: BorderRadius.circular(20),
                  child: const Padding(
                    padding: EdgeInsets.all(5),
                    child: Row(children: [
                      PlaneText('Ver rotas', style: TextStyle(color: ppBlueLight, fontSize: 9, fontWeight: FontWeight.w800)),
                      SizedBox(width: 3),
                      Icon(Icons.arrow_forward_rounded, size: 12, color: ppBlueLight),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 15),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _feedChip('FOR_YOU', 'Para ti', Icons.auto_awesome_rounded),
              _feedChip('FOLLOWING', 'A seguir', Icons.people_alt_rounded),
              _feedChip('POPULAR', 'Popular', Icons.trending_up_rounded),
            ]),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF111F36),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ppGold.withOpacity(0.25)),
            ),
            child: const Row(children: [
              Icon(Icons.tune_rounded, color: ppGoldBright, size: 18),
              SizedBox(width: 8),
              PlaneText('Filtrar por país', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
              Spacer(),
              Icon(Icons.expand_more_rounded, color: Colors.white60),
            ]),
          ),
          const SizedBox(height: 9),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _skyFilterChip(null, '🌍 Mundo'),
              _skyFilterChip('MZ', '🇲🇿 Moçambique'),
              _skyFilterChip('BR', '🇧🇷 Brasil'),
              _skyFilterChip('PT', '🇵🇹 Portugal'),
              _skyFilterChip('JP', '🇯🇵 Japão'),
              _skyFilterChip('IN', '🇮🇳 Índia'),
            ]),
          ),
          const SizedBox(height: 13),
          if (_loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: ppGold)))
          else if (_error != null)
            GlassPanel(
              child: Column(children: [
                const Icon(Icons.cloud_off_outlined, color: Colors.orangeAccent, size: 34),
                const SizedBox(height: 8),
                PlaneText(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 10),
                OutlinedButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh), label: const PlaneText('Tentar novamente')),
              ]),
            )
          else if (_messages.isEmpty)
            GlassPanel(
              child: Column(children: [
                Icon(Icons.mark_email_unread_outlined, color: ppGoldBright, size: 34),
                SizedBox(height: 9),
                PlaneText(_feedMode == 'FOLLOWING' ? 'Ainda não há publicações de amigos.' : 'Ainda não há aviões neste céu.', style: const TextStyle(fontWeight: FontWeight.w900)),
                SizedBox(height: 5),
                PlaneText(_feedMode == 'FOLLOWING' ? 'Quando aceitares amizades, as publicações dessas pessoas aparecem aqui.' : 'Sê o primeiro a lançar uma mensagem pública para o mundo.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.4)),
              ]),
            )
          else
            for (final message in _messages) ...[
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1A32),
                  borderRadius: BorderRadius.circular(19),
                  border: Border.all(color: const Color(0x4450BCFF)),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 16, offset: const Offset(0, 7))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(13, 13, 10, 10),
                    child: Row(children: [
                      PilotAvatar(
                         fallbackLabel: message['pilot_name']?.toString(),
                         imageUrl: message['avatar_url']?.toString(),
                         size: 42,
                       ),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        PlaneText(message['pilot_name']?.toString() ?? 'Copiloto', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                        const SizedBox(height: 2),
                        PlaneText(
                          '${_countryFlag(message['sender_country_code']?.toString())} ${_skyCountryName(message['sender_country_code']?.toString())} · ${_timeAgo(message['created_at']?.toString())}',
                          style: const TextStyle(color: Colors.white60, fontSize: 10),
                        ),
                      ])),
                      if (message['is_own'] != 1 && message['is_own'] != true)
                        PopupMenuButton<String>(
                          tooltip: PaperPlaneLocale.translate('Mais opções'),
                          icon: const Icon(Icons.more_horiz_rounded, color: Colors.white70),
                          onSelected: (action) async {
                            final airplaneId = message['id'].toString();
                            if (action == 'report') {
                              await showReportDialog(context, airplaneId);
                            } else if (action == 'block') {
                              try {
                                await PaperPlaneApi.instance.blockSenderOfPlane(airplaneId);
                                await _refresh();
                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: PlaneText('Remetente bloqueado.')));
                              } catch (error) {
                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(error is PaperPlaneApiException ? error.message : 'Não foi possível bloquear esta conta.')));
                              }
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'report', child: PlaneText('Denunciar mensagem')),
                            PopupMenuItem(value: 'block', child: PlaneText('Bloquear remetente')),
                          ],
                        ),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 1, 12, 5),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 13, 14, 15),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(17),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF102D55), Color(0xFF0C1C38), Color(0xFF181640)],
                        ),
                        border: Border.all(color: ppBlueLight.withOpacity(0.22)),
                      ),
                      child: Stack(children: [
                        const Positioned(
                          right: 0,
                          top: 0,
                          child: Icon(Icons.send_rounded, size: 42, color: Color(0x2257D6FF)),
                        ),
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            const Icon(Icons.flight_takeoff_rounded, color: ppBlueLight, size: 13),
                            const SizedBox(width: 6),
                            PlaneText(
                              '${PaperPlaneLocale.translate('AVIÃO PÚBLICO')} · ${(message['plane_model'] ?? 'DART').toString()}',
                              style: const TextStyle(color: ppBlueLight, fontSize: 8, letterSpacing: 0.9, fontWeight: FontWeight.w900),
                            ),
                          ]),
                          const SizedBox(height: 11),
                          Padding(
                            padding: const EdgeInsets.only(right: 34),
                            child: PlaneText(
                              message['message_text']?.toString() ?? '',
                              style: const TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: 54,
                            height: 2,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              gradient: const LinearGradient(colors: [ppBlueLight, Colors.transparent]),
                            ),
                          ),
                        ]),
                      ]),
                    ),
                  ),
                  const Divider(color: Color(0x223F74B6), height: 18),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(7, 0, 9, 7),
                    child: Row(children: [
                      TextButton.icon(
                        onPressed: _likingIds.contains(message['id'].toString()) ? null : () => _like(message['id'].toString()),
                        icon: _likingIds.contains(message['id'].toString())
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: ppBlueLight))
                            : Icon(message['liked_by_me'] == 1 || message['liked_by_me'] == true ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: message['liked_by_me'] == 1 || message['liked_by_me'] == true ? const Color(0xFFFF5D91) : ppBlueLight, size: 18),
                        label: PlaneText((message['likes_count'] ?? 0).toString(), style: const TextStyle(color: Colors.white70)),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => _showReplies(message['id'].toString()),
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17, color: ppGoldBright),
                        label: PlaneText('Responder · ${message['replies_count'] ?? 0}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                      ),
                    ]),
                  ),
                ]),
              ),
            ],
        ],
      ),
    );
  }

  Widget _feedChip(String value, String label, IconData icon) {
    final selected = _feedMode == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: selected,
        onSelected: (_) {
          if (_feedMode == value) return;
          setState(() => _feedMode = value);
          _refresh();
        },
        avatar: Icon(icon, size: 14, color: selected ? Colors.white : ppBlueLight),
        label: PlaneText(label),
        selectedColor: const Color(0xFF176BD5),
        backgroundColor: const Color(0xFF10213A),
        side: BorderSide(color: selected ? ppBlueLight.withOpacity(0.65) : Colors.white.withOpacity(0.12)),
        labelStyle: TextStyle(color: selected ? Colors.white : Colors.white70, fontSize: 11, fontWeight: FontWeight.w800),
        showCheckmark: false,
      ),
    );
  }

  Widget _skyFilterChip(String? code, String label) {
    final selected = _selectedCountry == code;
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: ChoiceChip(
        selected: selected,
        onSelected: (_) {
          setState(() => _selectedCountry = code);
          _refresh();
        },
        label: PlaneText(label),
        selectedColor: ppGold,
        backgroundColor: const Color(0xFF172844),
        side: BorderSide(color: selected ? ppGold : Colors.white.withOpacity(0.12)),
        labelStyle: TextStyle(color: selected ? ppNavy : Colors.white70, fontSize: 10, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Map<String, dynamic> _profile = {};
  bool _loading = true;
  bool _uploadingAvatar = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }


  Future<void> _changeAvatar() async {
    if (_uploadingAvatar) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 86,
    );
    if (picked == null || !mounted) return;
    final fileSize = await picked.length();
    if (fileSize > 5 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: PlaneText('A fotografia deve ter no máximo 5 MB.')),
      );
      return;
    }
    setState(() => _uploadingAvatar = true);
    try {
      await PaperPlaneApi.instance.uploadProfileAvatar(picked.path);
      final updated = await PaperPlaneApi.instance.getProfile();
      if (!mounted) return;
      setState(() => _profile = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: PlaneText('Fotografia de perfil atualizada.')),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is PaperPlaneApiException ? error.message : 'Não foi possível atualizar a fotografia.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(message)));
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _removeAvatar() async {
    if (_uploadingAvatar) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF172844),
        title: const PlaneText('Remover fotografia?'),
        content: const PlaneText('O teu perfil voltará a mostrar o avatar gráfico do Paper Plane.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const PlaneText('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: ppBlue, foregroundColor: Colors.white),
            child: const PlaneText('Remover'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _uploadingAvatar = true);
    try {
      await PaperPlaneApi.instance.deleteProfileAvatar();
      final updated = await PaperPlaneApi.instance.getProfile();
      if (!mounted) return;
      setState(() => _profile = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: PlaneText('Fotografia removida.')),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is PaperPlaneApiException ? error.message : 'Não foi possível remover a fotografia.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(message)));
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      await PaperPlaneAuth.requireSignedInPilot();
      final result = await PaperPlaneApi.instance.getProfile();
      if (!mounted) return;
      setState(() {
        _profile = result;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is PaperPlaneApiException ? error.message : 'Não foi possível carregar o perfil online.';
      });
    }
  }

  Future<void> _copyInvite(String handle) async {
    final link = PaperPlaneApi.instance.buildFriendInviteLink(handle);
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: PlaneText('Link de convite copiado.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pilot = _profile['pilot'] as Map<String, dynamic>? ?? const {};
    final stats = _profile['stats'] as Map<String, dynamic>? ?? const {};
    final complete = pilot['profile_completed'] == 1;
    final name = pilot['pilot_name']?.toString() ?? 'Piloto';
    final handle = pilot['pilot_handle']?.toString();
    final avatarUrl = pilot['avatar_url']?.toString();
    final country = pilot['country_code']?.toString();
    final sent = int.tryParse(stats['sent']?.toString() ?? '') ?? 0;
    final received = int.tryParse(stats['received']?.toString() ?? '') ?? 0;

    return RefreshIndicator(
      color: ppGold,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        children: [
          Row(children: [
            const Expanded(child: PlaneText('Perfil & Convidar', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800))),
            IconButton(onPressed: () => ppPush(context, const SettingsScreen()), icon: const Icon(Icons.settings_outlined, color: ppGold)),
          ]),
          if (_loading)
            const Padding(padding: EdgeInsets.all(38), child: Center(child: CircularProgressIndicator(color: ppGold)))
          else if (_error != null)
            GlassPanel(
              child: Column(children: [
                const Icon(Icons.cloud_off_outlined, color: Colors.orangeAccent, size: 30),
                const SizedBox(height: 8),
                PlaneText(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 9),
                OutlinedButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh), label: const PlaneText('Tentar novamente')),
              ]),
            )
          else ...[
            GlassPanel(
              highlight: true,
              child: Row(children: [
                PilotAvatar(fallbackLabel: name, imageUrl: avatarUrl, size: 76),
                const SizedBox(width: 15),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  PlaneText(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  if (handle != null) PlaneText('@' + handle, style: const TextStyle(color: ppGoldBright)),
                  const SizedBox(height: 4),
                  PlaneText(country == null ? 'País não definido' : _countryFlag(country) + ' ' + _countryName(country), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  const SizedBox(height: 4),
                  PlaneText(complete ? 'Perfil sincronizado' : 'Perfil por completar', style: TextStyle(color: complete ? const Color(0xFF8DE0AF) : ppGold, fontSize: 11)),
                  if (complete) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _uploadingAvatar ? null : _changeAvatar,
                          icon: _uploadingAvatar
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.add_a_photo_outlined, size: 15),
                          label: PlaneText(_uploadingAvatar ? 'A enviar…' : (avatarUrl == null || avatarUrl.isEmpty ? 'Adicionar foto' : 'Alterar foto')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: ppGoldBright,
                            side: BorderSide(color: ppGold.withOpacity(0.55)),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          ),
                        ),
                        if (avatarUrl != null && avatarUrl.isNotEmpty)
                          TextButton.icon(
                            onPressed: _uploadingAvatar ? null : _removeAvatar,
                            icon: const Icon(Icons.delete_outline_rounded, size: 15),
                            label: const PlaneText('Remover'),
                            style: TextButton.styleFrom(foregroundColor: Colors.white60, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7)),
                          ),
                      ],
                    ),
                  ],
                ])),
              ]),
            ),
            if (!complete) ...[
              const SizedBox(height: 12),
              GoldButton(
                label: 'Completar perfil de copiloto',
                icon: Icons.person_add_alt_1_rounded,
                onPressed: () async {
                  final result = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => const PilotProfileSetupScreen()),
                  );
                  if (result == true) _refresh();
                },
              ),
            ],
            const SectionTitle('Resumo da conta'),
            GlassPanel(
              child: Row(children: [
                Expanded(child: _ProfileNumber(number: sent.toString(), label: 'Aviões enviados')),
                Container(width: 1, height: 55, color: Colors.white24),
                Expanded(child: _ProfileNumber(number: received.toString(), label: 'Aviões recebidos')),
              ]),
            ),
            const SectionTitle('Convida amigos para o Paper Plane'),
            GlassPanel(
              highlight: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.card_giftcard_rounded, color: ppGoldBright, size: 25),
                  SizedBox(width: 10),
                  Expanded(child: PlaneText('Cada convite aproxima mais o mundo.', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15))),
                ]),
                const SizedBox(height: 7),
                const PlaneText('Partilha o teu link para que outros copilotos possam encontrar-te e começar a trocar aviões.', style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4)),
                const SizedBox(height: 13),
                if (handle != null && handle.isNotEmpty)
                  Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                      child: QrImageView(
                        data: PaperPlaneApi.instance.buildFriendInviteLink(handle),
                        size: 86,
                        backgroundColor: Colors.white,
                        foregroundColor: ppNavy,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      PlaneText('@$handle', style: const TextStyle(color: ppGoldBright, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 5),
                      const PlaneText('O teu link de convite pessoal', style: TextStyle(color: Colors.white60, fontSize: 11)),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: () => _copyInvite(handle),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const PlaneText('Copiar convite'),
                        style: FilledButton.styleFrom(backgroundColor: ppBlue, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9)),
                      ),
                    ])),
                  ]),
              ]),
            ),
            const SectionTitle('Explorar o teu percurso'),
            _ProfileLink(
              icon: Icons.public_rounded,
              title: 'Atlas do Céu',
              subtitle: 'Países ligados às tuas cartas e modelos utilizados',
              onTap: () => ppPush(context, const SkyAtlasScreen()),
            ),
            _ProfileLink(
              icon: Icons.quiz_rounded,
              title: 'Quiz offline',
              subtitle: 'Geografia, natureza e cultura',
              onTap: () => ppPush(context, const QuizScreen()),
            ),
            const SectionTitle('Conta e preferências'),
            _ProfileLink(icon: Icons.manage_accounts_outlined, title: 'A minha conta', subtitle: 'Google · Email e palavra-passe', onTap: () => ppPush(context, AccountScreen(onAuthenticated: (_) => Navigator.of(context).pop()))),
            _ProfileLink(icon: Icons.translate, title: 'Idioma preferido', subtitle: 'Tradução de aviões e mensagens', onTap: () => ppPush(context, const SettingsScreen())),
            _ProfileLink(icon: Icons.shield_outlined, title: 'Segurança e privacidade', subtitle: 'Bloqueios, denúncias e controlos', onTap: () => ppPush(context, const SafetyScreen())),
            _ProfileLink(icon: Icons.help_outline, title: 'Ajuda e suporte', subtitle: 'Informações sobre o Paper Plane', onTap: () => showAboutDialog(context: context, applicationName: 'Paper Plane', applicationVersion: '0.1.0')),
          ],
          const SizedBox(height: 10),
          const PlaneText('Os dados do perfil e os totais são obtidos no servidor Paper Plane.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
        ],
      ),
    );
  }
}


class SkyAtlasScreen extends StatefulWidget {
  const SkyAtlasScreen({super.key});

  @override
  State<SkyAtlasScreen> createState() => _SkyAtlasScreenState();
}

class _SkyAtlasScreenState extends State<SkyAtlasScreen> {
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _countries = [];
  List<Map<String, dynamic>> _routes = [];
  Map<String, dynamic> _models = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      await PaperPlaneAuth.requireSignedInPilot();
      final result = await PaperPlaneApi.instance.getSkyAtlas();
      final countries = (result['countries'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (!mounted) return;
      setState(() {
        _stats = result['stats'] as Map<String, dynamic>? ?? {};
        _models = (_stats['models'] as Map?)?.cast<String, dynamic>() ?? {};
        _countries = countries;
        _routes = (result['routes'] as List<dynamic>? ?? const [])
            .whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is PaperPlaneApiException
            ? error.message
            : 'Não foi possível carregar o Atlas pela internet.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalDistance = int.tryParse(_stats['totalDistanceKm']?.toString() ?? '') ?? 0;
    final totalFlights = int.tryParse(_stats['totalFlights']?.toString() ?? '') ?? 0;
    final completed = int.tryParse(_stats['completedFlights']?.toString() ?? '') ?? 0;
    final active = int.tryParse(_stats['activeFlights']?.toString() ?? '') ?? 0;
    final countryCount = int.tryParse(_stats['countriesCount']?.toString() ?? '') ?? _countries.length;

    return ScreenFrame(
      title: 'Atlas do Céu',
      action: IconButton(
        onPressed: _refresh,
        tooltip: PaperPlaneLocale.translate('Atualizar atlas'),
        icon: const Icon(Icons.refresh_rounded, color: ppGoldBright),
      ),
      child: RefreshIndicator(
        color: ppGold,
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            const PlaneText(
              'O mundo que as tuas cartas estão a ligar.',
              style: TextStyle(color: Colors.white70, height: 1.45),
            ),
            const SizedBox(height: 15),
            if (_loading)
              const Center(child: Padding(
                padding: EdgeInsets.all(42),
                child: CircularProgressIndicator(color: ppGold),
              ))
            else if (_error != null)
              GlassPanel(
                child: Column(children: [
                  const Icon(Icons.cloud_off_outlined, color: Colors.orangeAccent, size: 32),
                  const SizedBox(height: 8),
                  PlaneText(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const PlaneText('Tentar novamente'),
                  ),
                ]),
              )
            else ...[
              Container(
                height: 245,
                margin: const EdgeInsets.only(bottom: 15),
                decoration: BoxDecoration(
                  color: const Color(0xFF07172F),
                  borderRadius: BorderRadius.circular(23),
                  border: Border.all(color: ppBlueLight.withOpacity(0.25)),
                  boxShadow: [BoxShadow(color: ppBlue.withOpacity(0.16), blurRadius: 18)],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(children: [
                  Positioned.fill(child: AnimatedFleetGlobe(routes: _routes)),
                  const Positioned(left: 16, bottom: 14, child: PlaneText(
                    'ROTAS DOS TEUS AVIÕES',
                    style: TextStyle(color: ppBlueLight, fontSize: 9, letterSpacing: 1.2, fontWeight: FontWeight.w900),
                  )),
                ]),
              ),
              GlassPanel(
                highlight: true,
                child: Column(children: [
                  const Icon(Icons.public_rounded, color: ppGoldBright, size: 52),
                  const SizedBox(height: 8),
                  PlaneText(countryCount.toString(), style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w900, color: ppGoldBright)),
                  const PlaneText('PAÍSES LIGADOS ÀS TUAS CARTAS', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 10, letterSpacing: 1.3)),
                  const SizedBox(height: 17),
                  Row(children: [
                    Expanded(child: _atlasStat('Quilómetros', totalDistance.toString(), Icons.route_rounded)),
                    Container(width: 1, height: 50, color: Colors.white24),
                    Expanded(child: _atlasStat('Voos concluídos', completed.toString(), Icons.mark_email_read_outlined)),
                    Container(width: 1, height: 50, color: Colors.white24),
                    Expanded(child: _atlasStat('Em curso', active.toString(), Icons.flight_takeoff_rounded)),
                  ]),
                ]),
              ),
              const SectionTitle('Países ligados'),
              if (_countries.isEmpty)
                const GlassPanel(
                  child: Column(children: [
                    Icon(Icons.explore_outlined, color: ppGoldBright, size: 34),
                    SizedBox(height: 9),
                    PlaneText('O teu atlas está à espera da primeira rota.', style: TextStyle(fontWeight: FontWeight.w800)),
                    SizedBox(height: 5),
                    PlaneText('Quando uma carta encontrar um destinatário e tiver uma rota registada, os países ligados aparecerão aqui.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.45)),
                  ]),
                )
              else
                for (final country in _countries) ...[
                  const SizedBox(height: 8),
                  GlassPanel(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(children: [
                      PlaneText(_countryFlag(country['code']?.toString()), style: const TextStyle(fontSize: 27)),
                      const SizedBox(width: 12),
                      Expanded(child: PlaneText(country['name']?.toString() ?? _countryName(country['code']?.toString()), style: const TextStyle(fontWeight: FontWeight.w800))),
                      const Icon(Icons.verified_rounded, color: ppGoldBright, size: 19),
                    ]),
                  ),
                ],
              const SectionTitle('Aviões do teu hangar'),
              GlassPanel(
                child: Row(children: [
                  Expanded(child: _modelStat('Dardo', (_models['DART'] ?? 0).toString(), Icons.bolt_rounded)),
                  Expanded(child: _modelStat('Planador', (_models['GLIDER'] ?? 0).toString(), Icons.airplanemode_active_rounded)),
                  Expanded(child: _modelStat('Andorinha', (_models['SWALLOW'] ?? 0).toString(), Icons.airplanemode_active_rounded)),
                ]),
              ),
              const SizedBox(height: 10),
              PlaneText(
                totalFlights == 0
                    ? 'Os dados serão acrescentados quando o servidor registar os teus voos.'
                    : '$totalFlights aviões registados na tua conta.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white38, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _atlasStat(String label, String value, IconData icon) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 5),
    child: Column(children: [
      Icon(icon, color: ppGoldBright, size: 19),
      const SizedBox(height: 5),
      PlaneText(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: ppGoldBright)),
      PlaneText(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 9, color: Colors.white60)),
    ]),
  );

  Widget _modelStat(String title, String value, IconData icon) => Column(children: [
    Icon(icon, color: ppGoldBright, size: 25),
    const SizedBox(height: 5),
    PlaneText(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
    PlaneText(title, style: const TextStyle(fontSize: 10, color: Colors.white60)),
  ]);
}

class _ProfileNumber extends StatelessWidget {
  const _ProfileNumber({required this.number, required this.label});
  final String number;
  final String label;

  @override
  Widget build(BuildContext context) => Column(children: [
    PlaneText(number, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: ppGoldBright)),
    PlaneText(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
  ]);
}

class _ProfileLink extends StatelessWidget {
  const _ProfileLink({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: GlassPanel(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        child: Row(children: [
          Icon(icon, color: ppGoldBright, size: 25),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            PlaneText(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            PlaneText(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 12)),
          ])),
          const Icon(Icons.chevron_right, color: Colors.white54),
        ]),
      ),
    ),
  );
}


class ChamaScreen extends StatelessWidget {
  const ChamaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      title: 'Chama do Deserto',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 0, 17, 12),
            child: GlassPanel(
              highlight: true,
              child: Row(children: [
                const CircleAvatar(
                  radius: 27,
                  backgroundColor: Color(0xFF344C77),
                  child: Icon(Icons.person_rounded, color: ppGoldBright, size: 31),
                ),
                const SizedBox(width: 12),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  PlaneText('Piloto associado', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  PlaneText('Ligação privada de demonstração', style: TextStyle(color: Colors.white60, fontSize: 11)),
                ])),
                const Icon(Icons.local_fire_department_rounded, color: Color(0xFFFFA15A), size: 29),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17),
            child: GlassPanel(
              color: const Color(0xFF263D66),
              child: const Row(children: [
                Icon(Icons.local_fire_department_rounded, color: Color(0xFFFFAA65), size: 30),
                SizedBox(width: 10),
                Expanded(child: PlaneText('Uma chama precisa de respeito, cuidado e consentimento dos dois pilotos.', style: TextStyle(fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              children: const [
                _FlameBubble(text: 'Olá! Como está o teu dia? Espero que o deserto esteja mais calmo hoje ✨', time: 'ontem · 22:12', mine: false),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Center(
                    child: PlaneText('A conversa só continua com a escolha livre dos dois.', textAlign: TextAlign.center, style: TextStyle(color: ppGoldBright, fontSize: 11)),
                  ),
                ),
                _FlameBubble(text: 'Consegui ver as estrelas aqui esta noite. Foi muito bonito!', time: 'hoje · 09:34', mine: true),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 8, 15, 17),
            child: GlassPanel(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                const PlaneText('Pré-visualização — mensagens privadas ainda desativadas.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 11)),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: TextField(
                      enabled: false,
                      decoration: InputDecoration(
                        hintText: PaperPlaneLocale.translate('Enviar mensagem em papel...'),
                        filled: true,
                        fillColor: Color(0x3310182A),
                        border: OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.all(Radius.circular(18))),
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(onPressed: null, icon: const Icon(Icons.send_rounded, color: ppGold)),
                ]),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 7,
                  children: [
                    TextButton.icon(onPressed: () => ppPush(context, const SupportScreen()), icon: const Icon(Icons.support_agent_rounded), label: const PlaneText('Comunicar problema')),
                    TextButton.icon(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded), label: const PlaneText('Sair')),
                  ],
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _FlameBubble extends StatelessWidget {
  const _FlameBubble({required this.text, required this.time, required this.mine});
  final String text;
  final String time;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        margin: const EdgeInsets.symmetric(vertical: 7),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: mine ? const Color(0xFF385C9A) : const Color(0xFF1A2B49),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 4),
            bottomRight: Radius.circular(mine ? 4 : 18),
          ),
          border: Border.all(color: Colors.white.withOpacity(0.10)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          PlaneText(text, style: const TextStyle(fontSize: 15, height: 1.4)),
          const SizedBox(height: 6),
          PlaneText(time, style: const TextStyle(fontSize: 10, color: Colors.white60)),
        ]),
      ),
    );
  }
}

class InviteScreen extends StatelessWidget {
  const InviteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      title: 'Convidar e partilhar',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
        children: [
          const SizedBox(height: 8),
          const Center(child: PlaneMark(width: 120)),
          const SizedBox(height: 20),
          const PlaneText('Convida amigos para voar', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 7),
          const PlaneText('Partilha o teu convite e espalha palavras gentis.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 24),
          GlassPanel(
            highlight: true,
            child: Column(children: [
              const PlaneText('O teu link de convite', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 9),
              Row(children: [
                const Expanded(child: SelectableText('paperplane.app/invite/P7X9K2', style: TextStyle(color: ppGoldBright, fontWeight: FontWeight.w700))),
                IconButton(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: PlaneText('O link será disponibilizado após configurar os convites.'))),
                  icon: const Icon(Icons.copy_rounded, color: ppGold),
                ),
              ]),
            ]),
          ),
          const SizedBox(height: 22),
          Center(
            child: GlassPanel(
              padding: const EdgeInsets.all(18),
              child: SizedBox(
                width: 155,
                height: 155,
                child: CustomPaint(painter: QrPlaceholderPainter()),
              ),
            ),
          ),
          const SizedBox(height: 9),
          const PlaneText('Código QR de convite (pré-visualização)', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 22),
          GoldButton(label: 'Partilhar convite', icon: Icons.ios_share_rounded, onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: PlaneText('A partilha será ligada quando o link estiver ativo.')))),
          const SizedBox(height: 12),
          SoftButton(label: 'Copiar link', icon: Icons.copy_rounded, onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: PlaneText('Link de demonstração — ainda não ativo.')))),
          const SizedBox(height: 15),
          const PlaneText('Os convites e recompensas serão ativados após a configuração da conta e do servidor.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11)),
        ],
      ),
    );
  }
}

class QrPlaceholderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 21;
    final bg = Paint()..color = Colors.white;
    final dark = Paint()..color = const Color(0xFF13203A);
    canvas.drawRect(Offset.zero & size, bg);
    final random = math.Random(42);
    for (var y = 0; y < 21; y++) {
      for (var x = 0; x < 21; x++) {
        final inFinder = _finder(x, y, 0, 0) || _finder(x, y, 14, 0) || _finder(x, y, 0, 14);
        if (inFinder) continue;
        if (random.nextBool()) canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), dark);
      }
    }
    _drawFinder(canvas, cell, 0, 0, dark, bg);
    _drawFinder(canvas, cell, 14, 0, dark, bg);
    _drawFinder(canvas, cell, 0, 14, dark, bg);
  }

  bool _finder(int x, int y, int fx, int fy) => x >= fx && x < fx + 7 && y >= fy && y < fy + 7;

  void _drawFinder(Canvas canvas, double cell, int x, int y, Paint dark, Paint bg) {
    canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, 7 * cell, 7 * cell), dark);
    canvas.drawRect(Rect.fromLTWH((x + 1) * cell, (y + 1) * cell, 5 * cell, 5 * cell), bg);
    canvas.drawRect(Rect.fromLTWH((x + 2) * cell, (y + 2) * cell, 3 * cell, 3 * cell), dark);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _countries = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      await PaperPlaneAuth.requireSignedInPilot();
      final data = await PaperPlaneApi.instance.getSkyAtlas();
      final raw = data['countries'] as List<dynamic>? ?? const [];
      if (!mounted) return;
      setState(() {
        _stats = data['stats'] as Map<String, dynamic>? ?? {};
        _countries = raw.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e)).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is PaperPlaneApiException ? e.message : 'Não foi possível atualizar a coleção online.';
      });
    }
  }

  int _number(String key) => int.tryParse(_stats[key]?.toString() ?? '') ?? 0;

  @override
  Widget build(BuildContext context) {
    final flights = _number('totalFlights');
    final countries = _number('countriesCount');
    final distance = _number('totalDistanceKm');
    final completed = _number('completedFlights');
    final active = _number('activeFlights');

    return ScreenFrame(
      title: 'A minha coleção',
      action: IconButton(
        onPressed: _load,
        tooltip: PaperPlaneLocale.translate('Atualizar coleção'),
        icon: const Icon(Icons.refresh_rounded, color: ppGoldBright),
      ),
      child: RefreshIndicator(
        color: ppGold,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(36),
                child: Center(child: CircularProgressIndicator(color: ppGold)),
              )
            else if (_error != null)
              GlassPanel(child: Column(children: [
                const Icon(Icons.cloud_off_rounded, color: Colors.orangeAccent, size: 32),
                const SizedBox(height: 8),
                PlaneText(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const PlaneText('Tentar novamente')),
              ]))
            else ...[
              Row(children: [
                Expanded(child: _CollectionStat(value: flights.toString(), label: 'Voos totais')),
                const SizedBox(width: 9),
                Expanded(child: _CollectionStat(value: countries.toString(), label: 'Países')),
                const SizedBox(width: 9),
                Expanded(child: _CollectionStat(value: distance.toString(), label: 'km de voo')),
              ]),
              const SizedBox(height: 14),
              GlassPanel(
                child: Row(children: [
                  Expanded(child: _collectionMetric('Concluídos', completed, Icons.mark_email_read_outlined)),
                  Expanded(child: _collectionMetric('No ar', active, Icons.flight_takeoff_rounded)),
                ]),
              ),
              const SectionTitle('Emblemas conquistados'),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: 0.92,
                children: [
                  _BadgeTile(icon: Icons.military_tech, label: 'Primeiro voo', unlocked: flights >= 1),
                  _BadgeTile(icon: Icons.public, label: 'Viajante do mundo', unlocked: countries >= 3),
                  _BadgeTile(icon: Icons.favorite, label: 'Voo concluído', unlocked: completed >= 1),
                ],
              ),
              const SectionTitle('Países visitados'),
              if (_countries.isEmpty)
                const GlassPanel(
                  child: PlaneText('Ainda não há países registados nos teus voos. Quando uma rota real for concluída, os países aparecem aqui.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, height: 1.5)),
                )
              else
                for (final country in _countries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassPanel(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(children: [
                        PlaneText(_countryFlag(country['code']?.toString()), style: const TextStyle(fontSize: 27)),
                        const SizedBox(width: 12),
                        Expanded(child: PlaneText(country['name']?.toString() ?? 'País', style: const TextStyle(fontWeight: FontWeight.w800))),
                        const Icon(Icons.verified_rounded, color: ppGoldBright, size: 19),
                      ]),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _collectionMetric(String label, int value, IconData icon) => Column(children: [
    Icon(icon, color: ppGoldBright, size: 22),
    const SizedBox(height: 5),
    PlaneText(value.toString(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
    PlaneText(label, style: const TextStyle(fontSize: 11, color: Colors.white60)),
  ]);
}

class _CollectionStat extends StatelessWidget {
  const _CollectionStat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => GlassPanel(
    padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 7),
    highlight: true,
    child: Column(children: [
      FittedBox(child: PlaneText(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: ppGoldBright))),
      const SizedBox(height: 5),
      PlaneText(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 11)),
    ]),
  );
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.icon, required this.label, required this.unlocked});
  final IconData icon;
  final String label;
  final bool unlocked;

  @override
  Widget build(BuildContext context) => GlassPanel(
    padding: const EdgeInsets.all(8),
    highlight: unlocked,
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, color: unlocked ? ppGoldBright : Colors.white24, size: 35),
      const SizedBox(height: 8),
      PlaneText(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: unlocked ? Colors.white : Colors.white38)),
      const SizedBox(height: 4),
      PlaneText(unlocked ? 'Conquistado' : 'Por conquistar', style: const TextStyle(fontSize: 9, color: Colors.white38)),
    ]),
  );
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _language = 'pt';
  bool _loadingLanguage = true;

  static const Map<String, String> _languageNames = {
    'pt': 'Português',
    'en': 'English',
    'es': 'Español',
    'fr': 'Français',
    'de': 'Deutsch',
  };

  @override
  void initState() {
    super.initState();
    _loadLanguagePreference();
  }

  Future<void> _loadLanguagePreference() async {
    if (!FirebaseRuntime.isInitialized || !PaperPlaneApi.isConfigured) {
      if (mounted) setState(() => _loadingLanguage = false);
      return;
    }
    try {
      final result = await PaperPlaneApi.instance.getProfile();
      final pilot = result['pilot'] as Map<String, dynamic>? ?? const {};
      if (mounted) {
        setState(() {
          final savedLanguage = pilot['preferred_language']?.toString() ?? pilot['language']?.toString() ?? 'pt';
          _language = PaperPlaneLocale.supportedLanguages.contains(savedLanguage) ? savedLanguage : 'pt';
          PaperPlaneLocale.setLanguage(_language);
          _loadingLanguage = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingLanguage = false);
    }
  }

  Future<void> _openWebsitePage(String path) async {
    final uri = Uri.https('paper-plane.nexaurenstore.workers.dev', path);
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: PlaneText('Não foi possível abrir a página.')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: PlaneText('Não foi possível abrir a página.')),
      );
    }
  }

  Future<void> _changeLanguage() async {
    if (_loadingLanguage || !FirebaseRuntime.isInitialized || !PaperPlaneApi.isConfigured) return;
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF142541),
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
          children: [
            const PlaneText('Idioma da aplicação', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            const PlaneText(
              'A aplicação, os aviões recebidos e as notificações usam este idioma.',
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
            const SizedBox(height: 10),
            for (final entry in _languageNames.entries)
              ListTile(
                leading: Icon(
                  _language == entry.key ? Icons.check_circle_rounded : Icons.language_rounded,
                  color: _language == entry.key ? ppGoldBright : Colors.white54,
                ),
                title: PlaneText(entry.value),
                onTap: () => Navigator.pop(sheetContext, entry.key),
              ),
          ],
        ),
      ),
    );
    if (selected == null || selected == _language) return;
    try {
      await PaperPlaneApi.instance.updateLanguagePreference(selected);
      PaperPlaneLocale.setLanguage(selected);
      if (!mounted) return;
      setState(() => _language = selected);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: PlaneText('Idioma preferido alterado para ' + (_languageNames[selected] ?? selected) + '.')),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is PaperPlaneApiException
          ? error.message
          : 'Não foi possível alterar o idioma preferido.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: PlaneText(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      title: 'Configurações',
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [
        const SectionTitle('Preferências'),
        GlassPanel(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.translate_rounded, color: ppGoldBright),
            title: const PlaneText('Idioma da aplicação'),
            subtitle: PlaneText(
              _loadingLanguage
                  ? 'A consultar o idioma da tua conta…'
                  : _languageNames[_language] ?? _language,
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
            trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
            onTap: _loadingLanguage ? null : _changeLanguage,
          ),
        ),
        const SizedBox(height: 10),
        GlassPanel(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.notifications_active_outlined, color: ppGoldBright),
            title: const PlaneText('Notificações'),
            subtitle: const PlaneText(
              'A permissão é controlada pelo Android. Podes alterá-la nas definições do dispositivo.',
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ),
        ),
        const SectionTitle('Conta'),
        _ProfileLink(icon: Icons.manage_accounts_outlined, title: 'A minha conta', subtitle: 'Google · Email e palavra-passe', onTap: () => ppPush(context, const AccountScreen())),
        _ProfileLink(icon: Icons.shield_outlined, title: 'Segurança e privacidade', subtitle: 'Bloqueios, denúncias e controlos', onTap: () => ppPush(context, const SafetyScreen())),
        _ProfileLink(icon: Icons.help_outline, title: 'Ajuda e suporte', subtitle: 'Comunicar problemas e acompanhar pedidos', onTap: () => ppPush(context, const SupportScreen())),
        const SectionTitle('Informação do Paper Plane'),
        _ProfileLink(icon: Icons.public_outlined, title: 'Site oficial', subtitle: 'Conhece o projeto e acompanha as novidades', onTap: () => _openWebsitePage('/')),
        _ProfileLink(icon: Icons.info_outline_rounded, title: 'Sobre o Paper Plane', subtitle: 'A ideia e os princípios do aplicativo', onTap: () => _openWebsitePage('/about')),
        _ProfileLink(icon: Icons.newspaper_rounded, title: 'Novidades', subtitle: 'Notas de versão e melhorias', onTap: () => _openWebsitePage('/news')),
        _ProfileLink(icon: Icons.privacy_tip_outlined, title: 'Política de privacidade', subtitle: 'Como os teus dados são tratados', onTap: () => _openWebsitePage('/privacy')),
        _ProfileLink(icon: Icons.gavel_rounded, title: 'Termos e condições', subtitle: 'Regras de utilização', onTap: () => _openWebsitePage('/terms')),
        _ProfileLink(icon: Icons.quiz_outlined, title: 'Perguntas frequentes', subtitle: 'Respostas sobre voos, notificações e segurança', onTap: () => _openWebsitePage('/faq')),
        _ProfileLink(icon: Icons.support_agent_rounded, title: 'Suporte no site', subtitle: 'Informação para resolver problemas', onTap: () => _openWebsitePage('/support')),
        const SizedBox(height: 12),
        const PlaneText('As notificações são sincronizadas com a conta e podem ser desativadas a qualquer momento.', style: TextStyle(color: Colors.white38, fontSize: 11)),
      ]),
    );
  }
}


class SafetyScreen extends StatefulWidget {
  const SafetyScreen({super.key});

  @override
  State<SafetyScreen> createState() => _SafetyScreenState();
}

class _SafetyScreenState extends State<SafetyScreen> {
  bool _loading = true;
  bool _saving = false;
  bool _acceptRandomMail = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadPreference();
  }

  Future<void> _loadPreference() async {
    try {
      final result = await PaperPlaneApi.instance.getProfile();
      final pilot = result['pilot'] as Map<String, dynamic>? ?? const {};
      if (!mounted) return;
      setState(() {
        final value = pilot['accept_random_mail'];
        _acceptRandomMail = value == 1 || value == true;
        _loading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error is PaperPlaneApiException
            ? error.message
            : 'Não foi possível carregar as definições de segurança.';
      });
    }
  }

  Future<void> _setRandomMail(bool enabled) async {
    if (_saving) return;
    if (enabled) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF10213E),
          title: const PlaneText('Ativar aviões aleatórios?'),
          content: const PlaneText(
            'Outros pilotos elegíveis poderão enviar-te cartas. A correspondência usa a faixa etária declarada no perfil, mas essa declaração não confirma a idade nem a identidade. Podes desligar esta opção a qualquer momento.',
            style: TextStyle(color: Colors.white70, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const PlaneText('Agora não'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: ppBlue),
              child: const PlaneText('Ativar receção'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
    }

    setState(() => _saving = true);
    try {
      final result = await PaperPlaneApi.instance.updateRandomMailPreference(enabled);
      if (!mounted) return;
      final saved = result['accept_random_mail'] == 1 ||
          result['accept_random_mail'] == true;
      setState(() {
        _acceptRandomMail = saved;
        _loadError = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: PlaneText(saved
              ? 'Receção de aviões aleatórios ativada.'
              : 'Receção de aviões aleatórios desativada.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: PlaneText(error is PaperPlaneApiException
              ? error.message
              : 'Não foi possível guardar esta definição.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      title: 'Segurança e privacidade',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          const GlassPanel(
            highlight: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.shield_moon_outlined, color: ppGoldBright, size: 38),
              SizedBox(height: 12),
              PlaneText('Proteção antes da entrega', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              SizedBox(height: 7),
              PlaneText(
                'A correspondência aleatória usa a faixa etária declarada no perfil para separar grupos. É uma declaração do próprio utilizador, não uma verificação de identidade nem uma prova de idade.',
                style: TextStyle(color: Colors.white70, height: 1.5),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          GlassPanel(
            highlight: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.mark_email_unread_outlined, color: ppBlueLight, size: 26),
                const SizedBox(width: 10),
                const Expanded(
                  child: PlaneText(
                    'Receber aviões aleatórios',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                ),
                if (_saving)
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: ppBlueLight),
                  )
                else if (_loading)
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: ppBlueLight),
                  )
                else
                  Switch.adaptive(
                    value: _acceptRandomMail,
                    onChanged: _setRandomMail,
                    activeColor: ppBlueLight,
                  ),
              ]),
              const SizedBox(height: 6),
              const PlaneText(
                'Desligado por defeito. Quando ativares, poderás receber cartas de outros pilotos elegíveis. Podes voltar a desligar quando quiseres.',
                style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.45),
              ),
              if (_loadError != null) ...[
                const SizedBox(height: 10),
                PlaneText(_loadError!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _loading ? null : () {
                      setState(() => _loading = true);
                      _loadPreference();
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const PlaneText('Tentar novamente'),
                  ),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          const SectionTitle('Controlos reais'),
          const GlassPanel(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.flag_outlined, color: ppGoldBright),
              SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                PlaneText('Denunciar uma carta', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 4),
                PlaneText('Abre o avião recebido e escolhe Denunciar. A denúncia é enviada ao servidor para revisão.', style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4)),
              ])),
            ]),
          ),
          const SizedBox(height: 10),
          const GlassPanel(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.block_rounded, color: ppGoldBright),
              SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                PlaneText('Bloquear um remetente', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 4),
                PlaneText('Abre o avião recebido e escolhe Bloquear. O servidor impede novas correspondências entre as duas contas.', style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4)),
              ])),
            ]),
          ),
          const SizedBox(height: 10),
          const GlassPanel(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.visibility_off_outlined, color: ppGoldBright),
              SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                PlaneText('Identidade protegida', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 4),
                PlaneText('Nas cartas aleatórias, o remetente não recebe o teu nome de conta nem o teu identificador Firebase. O país é a única referência geográfica mostrada nesta versão.', style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4)),
              ])),
            ]),
          ),
          const SizedBox(height: 14),
          const PlaneText(
            'Não partilhes morada, contactos, palavras-passe, escola ou outros dados pessoais com desconhecidos. Se uma carta te fizer sentir desconfortável, não respondas: denuncia e bloqueia.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class WeeklyCountryScreen extends StatelessWidget {
  const WeeklyCountryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      title: 'País da semana',
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [
        GlassPanel(
          padding: const EdgeInsets.all(24),
          highlight: true,
          child: const Column(children: [
            PlaneText('🇯🇵', style: TextStyle(fontSize: 74)),
            SizedBox(height: 10),
            PlaneText('Japão', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
            PlaneText('Uma viagem de palavras até ao Japão', style: TextStyle(color: Colors.white70)),
          ]),
        ),
        const SizedBox(height: 15),
        GlassPanel(
          color: const Color(0xFF6D5325).withOpacity(0.42),
          child: const Row(children: [
            Icon(Icons.star_rounded, color: ppGoldBright, size: 35),
            SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              PlaneText('Bónus especial', style: TextStyle(color: ppGoldBright, fontWeight: FontWeight.w900)),
              PlaneText('Recompensas temáticas serão ativadas numa fase futura.', style: TextStyle(color: Colors.white70, fontSize: 12)),
            ])),
          ]),
        ),
        const SectionTitle('Mensagens do país'),
        const _SimpleMessage(country: 'Tóquio, Japão', flag: '🇯🇵', text: 'Que a tua noite seja tranquila e cheia de pequenas descobertas.'),
        const SizedBox(height: 10),
        const _SimpleMessage(country: 'Quioto, Japão', flag: '🇯🇵', text: 'Mesmo uma pequena palavra pode iluminar o dia de alguém.'),
        const SizedBox(height: 15),
        GoldButton(label: 'Escrever avião', icon: Icons.send_rounded, onPressed: () => ppPush(context, const WritePlaneScreen())),
      ]),
    );
  }
}

class _SimpleMessage extends StatelessWidget {
  const _SimpleMessage({required this.country, required this.flag, required this.text});
  final String country;
  final String flag;
  final String text;

  @override
  Widget build(BuildContext context) => GlassPanel(
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PlaneText(flag + '  ' + country, style: const TextStyle(color: ppGoldBright, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      PlaneText(text, style: const TextStyle(height: 1.5)),
    ]),
  );
}

