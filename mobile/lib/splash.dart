import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'modules/accounts/start_screens.dart';

/// Opening animation (same as the approved preview):
/// Ne3meh → the gold 3 grows to fill the screen, a shine sweeps across it and
/// it catches the light → it flips into ع → a shine sweeps across the ع →
/// the ع settles into the Arabic نعمة logo → Welcome screen.
/// Tap anywhere to skip.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  // The timeline below is written in "steps" (5.4 in total) and played 1.45× faster.
  static const _steps = 5.4;
  static const _speed = 1.45;

  // Where each piece sits in the original logo image (1196 × 680 px).
  static const _en = Rect.fromLTRB(8, 8, 1188, 286);
  static const _three = Rect.fromLTRB(389, 11, 583, 345);
  static const _ar = Rect.fromLTRB(79, 339, 1127, 673);
  static const _ain = Rect.fromLTRB(538, 411, 731, 673);

  static const _images = [
    'assets/splash_en.png',
    'assets/splash_3.png',
    'assets/splash_ain.png',
    'assets/splash_ar.png',
  ];

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_steps / _speed * 1000).round()),
  )..addStatusListener((s) {
      if (s == AnimationStatus.completed) _done();
    });

  bool _started = false;
  bool _left = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    Future.wait([for (final p in _images) precacheImage(AssetImage(p), context)]).whenComplete(() {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _done() {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (context, animation, secondary) => const WelcomeScreen(),
      transitionsBuilder: (context, animation, secondary, child) =>
          FadeTransition(opacity: animation, child: child),
    ));
  }

  static double _clamp01(double x) => x.clamp(0.0, 1.0);

  // Gentle ease in and out.
  static double _ease(double x) => -(math.cos(math.pi * x) - 1) / 2;

  // Progress (0 → 1) of the part of the timeline between steps [a] and [b].
  static double _part(double t, double a, double b, {bool eased = true}) {
    final x = _clamp01((t - a) / (b - a));
    return eased ? _ease(x) : x;
  }

  // A small swell that rises and falls back between steps [a] and [b].
  static double _swell(double t, double a, double b, double amount) =>
      1 + amount * math.sin(math.pi * _clamp01((t - a) / (b - a)));

  // [r] grown or shrunk by [k] around its centre.
  static Rect _scaled(Rect r, double k) => Rect.fromCenter(center: r.center, width: r.width * k, height: r.height * k);

  // Gold letter with a light streak sweeping across it (shine runs 0 → 1).
  Widget _gold(String image, double shine) {
    final img = Image.asset(image, fit: BoxFit.fill);
    if (shine <= 0 || shine >= 1) return img;
    final c = -0.3 + 1.6 * shine;
    final stops = [c - 0.14, c - 0.06, c, c + 0.06, c + 0.14].map(_clamp01).toList();
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) => LinearGradient(
        begin: const Alignment(-1, -0.4),
        end: const Alignment(1, 0.4),
        colors: const [
          Color(0x00FFFFFF),
          Color(0x59FFECBE),
          Color(0xF2FFFCF0),
          Color(0x59FFECBE),
          Color(0x00FFFFFF),
        ],
        stops: stops,
      ).createShader(bounds),
      child: img,
    );
  }

  Widget _flip(double angle, Widget child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0015)
          ..rotateY(angle),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.paper,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _done,
        child: LayoutBuilder(builder: (context, box) {
          final sw = box.maxWidth, sh = box.maxHeight;
          final s = sw * 0.8 / 1196;

          // Place [r] on screen so that its [group] is centred.
          Rect place(Rect r, Rect group) {
            final ox = (sw - group.width * s) / 2 - group.left * s;
            final oy = (sh - group.height * s) / 2 - group.top * s;
            return Rect.fromLTWH(ox + r.left * s, oy + r.top * s, r.width * s, r.height * s);
          }

          // [r] blown up to fill the screen.
          Rect big(Rect r) {
            final h = math.min(sh * 0.6, sw * 0.88 * r.height / r.width);
            return Rect.fromCenter(center: Offset(sw / 2, sh / 2), width: h * r.width / r.height, height: h);
          }

          final bigThree = big(_three);

          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value * _steps;
              final intro = _part(t, 0.0, 0.9);
              final grow = _part(t, 1.0, 2.1);
              final flip = _part(t, 2.7, 3.3);
              final settle = _part(t, 3.8, 4.6);
              final arabicIn = _part(t, 4.0, 4.8);

              final angle = flip * math.pi;
              final pop = 1 + 0.08 * math.sin(math.pi * flip);
              final showThree = angle <= math.pi / 2;

              final threeRect = _scaled(
                Rect.lerp(place(_three, _en), bigThree, grow)!,
                pop * _swell(t, 2.1, 2.7, 0.03) * (0.96 + 0.04 * intro),
              );
              final ainRect = _scaled(
                Rect.lerp(big(_ain), place(_ain, _ar), settle)!,
                pop * _swell(t, 3.3, 3.8, 0.03),
              );

              return Stack(children: [
                Positioned.fromRect(
                  rect: place(_en, _en),
                  child: Opacity(
                    opacity: intro * (1 - grow),
                    child: Image.asset(_images[0], fit: BoxFit.fill),
                  ),
                ),
                Positioned.fromRect(
                  rect: place(_ar, _ar),
                  child: Opacity(opacity: arabicIn, child: Image.asset(_images[3], fit: BoxFit.fill)),
                ),
                if (showThree)
                  Positioned.fromRect(
                    rect: threeRect,
                    child: Opacity(
                      opacity: intro,
                      child: _flip(angle, _gold(_images[1], _part(t, 2.05, 2.65, eased: false))),
                    ),
                  )
                else
                  Positioned.fromRect(
                    rect: ainRect,
                    child: _flip(angle - math.pi, _gold(_images[2], _part(t, 3.3, 3.8, eased: false))),
                  ),
                // The gold 3 catching the light, once.
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _Glint(
                        progress: (t - 2.3) / 0.45,
                        at: Offset(bigThree.left + bigThree.width * 0.8, bigThree.top + bigThree.height * 0.16),
                        size: 18 * sw / 288,
                      ),
                    ),
                  ),
                ),
              ]);
            },
          );
        }),
      ),
    );
  }
}

/// A single four-point flash of light, like a gold coin catching the sun.
class _Glint extends CustomPainter {
  const _Glint({required this.progress, required this.at, required this.size});

  final double progress; // 0 → 1 while visible
  final Offset at;
  final double size;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    if (progress <= 0 || progress >= 1) return;
    final g = math.sin(math.pi * progress);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(0.35 * progress);

    final glow = size * 0.9 * g;
    canvas.drawCircle(
      Offset.zero,
      glow,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [
          Color.fromRGBO(255, 244, 214, 0.85 * g),
          const Color.fromRGBO(255, 220, 150, 0),
        ]).createShader(Rect.fromCircle(center: Offset.zero, radius: glow)),
    );

    final ray = Paint()
      ..blendMode = BlendMode.plus
      ..color = Color.fromRGBO(255, 250, 235, g);
    final long = size * g, thin = size * 0.07 * g + 0.6;
    for (final (w, h) in [(long, thin), (thin, long)]) {
      canvas.drawPath(
        Path()
          ..moveTo(-w, 0)
          ..lineTo(0, -h)
          ..lineTo(w, 0)
          ..lineTo(0, h)
          ..close(),
        ray,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Glint old) => old.progress != progress || old.at != at || old.size != size;
}
