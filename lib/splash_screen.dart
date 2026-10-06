import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'service/app_initializer.dart';

const _red = Color(0xFFF20A46);

class SplashScreen extends StatefulWidget {
  final WidgetBuilder destination;
  final Future<void> Function()? initializer;
  final Duration minimumDuration;

  const SplashScreen({
    super.key,
    required this.destination,
    this.initializer,
    this.minimumDuration = const Duration(milliseconds: 2400),
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  bool isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    _initializeApp();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.stop();
    } else if (!_animation.isAnimating) {
      _animation.repeat();
    }
  }

  Future<void> _initializeApp() async {
    if (!isLoading) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      setState(() {
        isLoading = true;
        _error = null;
      });
    }
    final watch = Stopwatch()..start();
    String? failure;
    try {
      await (widget.initializer ?? initializeApp)();
    } on StartupException catch (error) {
      failure = error.message;
    } catch (_) {
      failure = 'Failed to load configuration. Please check your internet connection.';
    }
    final remaining = widget.minimumDuration - watch.elapsed;
    if (remaining > Duration.zero) await Future<void>.delayed(remaining);
    if (!mounted) return;
    if (failure != null) {
      setState(() {
        isLoading = false;
        _error = failure;
      });
      _showErrorSnackbar(failure);
      return;
    }
    await Navigator.of(context).pushReplacement<void, void>(
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            widget.destination(context),
        transitionDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 650),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOut,
              ),
              child: child,
            ),
      ),
    );
  }

  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: const Color(0xFF45202B),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            math.max(
              16,
              MediaQuery.sizeOf(context).height -
                  MediaQuery.paddingOf(context).top -
                  150,
            ),
          ),
        ),
      );
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF090D0E),
    body: Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _animation,
            builder: (context, child) =>
                CustomPaint(painter: _AtmospherePainter(_animation.value)),
          ),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 560;
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 24,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const FittedBox(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.circle, color: _red, size: 7),
                              SizedBox(width: 9),
                              Text(
                                'THE GAME STARTS HERE',
                                style: TextStyle(
                                  color: Color(0xFF96A4A9),
                                  fontSize: 10,
                                  letterSpacing: 3,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: compact ? 20 : 54),
                        AnimatedBuilder(
                          animation: _animation,
                          builder: (context, child) => Transform.scale(
                            scale:
                                1 +
                                .035 * math.sin(_animation.value * math.pi * 4),
                            child: child,
                          ),
                          child: Container(
                            width: compact ? 112 : 164,
                            height: compact ? 112 : 164,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const RadialGradient(
                                colors: [Color(0xFF3B1320), Color(0xFF17191C)],
                              ),
                              border: Border.all(
                                color: _red.withValues(alpha: .55),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: _red.withValues(alpha: .18),
                                  blurRadius: 65,
                                  spreadRadius: 12,
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.sports_soccer,
                              color: _red,
                              size: compact ? 62 : 90,
                            ),
                          ),
                        ),
                        SizedBox(height: compact ? 22 : 42),
                        const Text(
                          'YASIS',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 54,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 7,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(width: 30, child: Divider(color: _red)),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 14),
                              child: Text(
                                'TV',
                                style: TextStyle(
                                  color: _red,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 6,
                                ),
                              ),
                            ),
                            SizedBox(width: 30, child: Divider(color: _red)),
                          ],
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Every match. Every moment.',
                          style: TextStyle(
                            color: Color(0xFF96A4A9),
                            fontSize: 14,
                          ),
                        ),
                        SizedBox(height: compact ? 24 : 62),
                        if (isLoading) ...[
                          SizedBox(
                            width: 120,
                            child: LinearProgressIndicator(
                              value: MediaQuery.disableAnimationsOf(context)
                                  ? .45
                                  : null,
                              minHeight: 2,
                              color: _red,
                              backgroundColor: Color(0xFF283036),
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Getting ready for kickoff',
                            style: TextStyle(
                              color: Color(0xFF96A4A9),
                              fontSize: 12,
                            ),
                          ),
                        ] else ...[
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFD2D9DC),
                              fontSize: 13,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: _initializeApp,
                            style: FilledButton.styleFrom(
                              backgroundColor: _red,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Retry'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _AtmospherePainter extends CustomPainter {
  final double phase;
  _AtmospherePainter(this.phase);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * .37);
    final radius = size.width * .65;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [_red.withValues(alpha: .10), Colors.transparent],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var ring = 0; ring < 3; ring++) {
      final r = size.width * (.32 + ring * .17);
      stroke.color = _red.withValues(alpha: .08 + ring * .025);
      canvas.drawCircle(center, r, stroke);
      stroke.color = _red.withValues(alpha: .3);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        phase * math.pi * 2 * (ring.isEven ? 1 : -1) + ring,
        math.pi * .3,
        false,
        stroke,
      );
    }
    for (var i = 0; i < 26; i++) {
      final x = ((i * .61803398875) % 1) * size.width;
      final y =
          ((i * .137 + phase * (i.isEven ? .25 : -.16)) % 1) * size.height;
      final opacity = .12 + .32 * (.5 + .5 * math.sin(phase * math.pi * 2 + i));
      canvas.drawCircle(
        Offset(x, y),
        i % 3 == 0 ? 2 : 1,
        Paint()
          ..color = (i.isEven ? _red : Colors.white).withValues(alpha: opacity),
      );
    }
    final pitch = Rect.fromLTWH(
      size.width * .10,
      size.height * .79,
      size.width * .8,
      size.height * .32,
    );
    stroke.color = const Color(0xFF7B9292).withValues(alpha: .07);
    canvas.drawRect(pitch, stroke);
    canvas.drawLine(
      Offset(pitch.center.dx, pitch.top),
      Offset(pitch.center.dx, pitch.bottom),
      stroke,
    );
    canvas.drawCircle(pitch.center, size.width * .12, stroke);
  }

  @override
  bool shouldRepaint(_AtmospherePainter oldDelegate) =>
      oldDelegate.phase != phase;
}
