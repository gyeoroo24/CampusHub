import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../auth/ui/auth_dialog.dart';

/// The page at `/`. The app's sections slowly orbit the headline with faint links and pulses
/// toward the centre. "Log in with IISc ID" opens the usual sign-in dialog on top of this page;
/// "Explore as guest" goes straight to Buy & Sell.
class LandingScreen extends ConsumerStatefulWidget {
  const LandingScreen({super.key});

  @override
  ConsumerState<LandingScreen> createState() => _LandingScreenState();
}

const _bg = Color(0xFFF8FAFC);
const _ink = Color(0xFF0F172A);
const _ink2 = Color(0xFF334155);
const _muted = Color(0xFF64748B);
const _line = Color(0xFFE2E8F0);
const _blue = Color(0xFF2563EB);
const _blueDark = Color(0xFF1D4ED8);
const _logo = 'assets/images/iisc_logo.jpg';

class _Module {
  final String label;
  final Color color;
  const _Module(this.label, this.color);
}

// The app's real sections.
const _modules = [
  _Module('Buy & Sell', Color(0xFF2563EB)),
  _Module('Lost & Found', Color(0xFF0D9488)),
  _Module('Courses', Color(0xFF4F46E5)),
  _Module('Placements', Color(0xFFD97706)),
  _Module('Events', Color(0xFFDB2777)),
  _Module('Mess', Color(0xFF16A34A)),
  _Module('Messages', Color(0xFF0EA5E9)),
];

class _LandingScreenState extends ConsumerState<LandingScreen>
    with TickerProviderStateMixin {
  final _sky = _Sky();
  late final Ticker _ticker = createTicker(_sky.step);
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _ticker.start();
    // Chip labels are painted on a canvas, so re-measure them once the web font arrives.
    GoogleFonts.pendingFonts([GoogleFonts.inter(fontWeight: FontWeight.w600)])
        .then((_) => _sky.fontsLoaded());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sky.still = MediaQuery.of(context).disableAnimations;
    if (_sky.still) {
      _intro.value = 1;
    } else if (!_intro.isAnimating && _intro.value == 0) {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _intro.dispose();
    _sky.dispose();
    super.dispose();
  }

  void _enterApp() {
    if (_left || !mounted) return;
    _left = true;
    context.go('/buy');
  }

  Future<void> _getStarted() async {
    final signedIn = await AuthDialog.ensureSignedIn(
      context,
      ref,
      message: 'Please enter your IISc email address to continue.',
    );
    if (signedIn) _enterApp();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final narrow = width < 720;
    final side = narrow ? 16.0 : 40.0;

    final content = Column(
      children: [
        _Rise(
          parent: _intro,
          start: 0,
          child: _Header(padding: side, narrow: narrow),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 56, 24, 64),
              child: _Hero(
                intro: _intro,
                width: width,
                narrow: narrow,
                onSignIn: _getStarted,
                onGuest: _enterApp,
              ),
            ),
          ),
        ),
        _Rise(
          parent: _intro,
          start: 0.4,
          child: _Footer(padding: side, width: width),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: _bg,
      body: MouseRegion(
        onHover: (e) => _sky.setMouse(e.localPosition),
        onExit: (_) => _sky.setMouse(null),
        child: Listener(
          onPointerDown: (e) => _sky.setMouse(e.localPosition),
          child: Stack(
            children: [
              const Positioned.fill(
                child: RepaintBoundary(child: CustomPaint(painter: _DotsPainter())),
              ),
              Positioned.fill(
                child: RepaintBoundary(
                  child: ExcludeSemantics(
                    child: CustomPaint(painter: _SkyPainter(_sky)),
                  ),
                ),
              ),
              const Positioned.fill(
                child: RepaintBoundary(child: CustomPaint(painter: _WashPainter())),
              ),
              // Fill the window; scroll if it is too short for the content.
              LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(child: content),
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

/// Fades and lifts its child in, during [start]..[start]+0.6 of the intro animation.
class _Rise extends StatelessWidget {
  final Animation<double> parent;
  final double start;
  final Widget child;

  const _Rise({required this.parent, required this.start, required this.child});

  @override
  Widget build(BuildContext context) {
    final curve = Interval(
      start,
      math.min(start + 0.6, 1),
      curve: const Cubic(0.2, 0.7, 0.2, 1),
    );
    return AnimatedBuilder(
      animation: parent,
      child: child,
      builder: (context, child) {
        final v = curve.transform(parent.value);
        return Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  final double padding;
  final bool narrow;

  const _Header({required this.padding, required this.narrow});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Padding(
          padding: EdgeInsets.fromLTRB(padding, narrow ? 18 : 28, padding, 0),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _blue,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: _blue.withValues(alpha: 0.45),
                      blurRadius: 24,
                      spreadRadius: -8,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Icon(Icons.school_outlined, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Text(
                'CampusHub',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: narrow ? 18 : 21,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: _ink,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _IiscPill(narrow: narrow),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IiscPill extends StatelessWidget {
  final bool narrow;

  const _IiscPill({required this.narrow});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(5, 5, narrow ? 12 : 16, 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _line.withValues(alpha: 0.9)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipOval(
            child: Container(
              color: Colors.white,
              width: 36,
              height: 36,
              child: Image.asset(
                _logo,
                fit: BoxFit.contain,
                semanticLabel: 'Indian Institute of Science logo',
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Indian Institute of Science',
                  style: GoogleFonts.inter(
                    fontSize: narrow ? 11.5 : 12.5,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                if (!narrow)
                  Text(
                    'Bengaluru',
                    style: GoogleFonts.inter(fontSize: 11, color: _muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final Animation<double> intro;
  final double width;
  final bool narrow;
  final VoidCallback onSignIn;
  final VoidCallback onGuest;

  const _Hero({
    required this.intro,
    required this.width,
    required this.narrow,
    required this.onSignIn,
    required this.onGuest,
  });

  @override
  Widget build(BuildContext context) {
    final size = (width * 0.06).clamp(40.0, 80.0);
    final headline = GoogleFonts.playfairDisplay(
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.08,
      letterSpacing: -size * 0.02,
      color: _ink,
    );

    final primary = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: _blue.withValues(alpha: 0.5),
            blurRadius: 32,
            spreadRadius: -12,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: FilledButton(
        onPressed: onSignIn,
        style: FilledButton.styleFrom(
          backgroundColor: _blue,
          foregroundColor: Colors.white,
          overlayColor: _blueDark,
          padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w600),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Log in with IISc ID'),
            SizedBox(width: 10),
            Icon(Icons.arrow_forward_rounded, size: 18),
          ],
        ),
      ),
    );
    final guest = OutlinedButton(
      onPressed: onGuest,
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.85),
        foregroundColor: _ink2,
        side: const BorderSide(color: _line),
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
        shape: const StadiumBorder(),
        textStyle: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w600),
      ),
      child: const Text('Explore as guest'),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Rise(parent: intro, start: 0.05, child: const _Eyebrow()),
        const SizedBox(height: 30),
        _Rise(
          parent: intro,
          start: 0.15,
          child: Column(
            children: [
              Text('The rhythm of campus,', textAlign: TextAlign.center, style: headline),
              ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (rect) => const LinearGradient(
                  colors: [_blueDark, _blue, Color(0xFF0D9488)],
                  stops: [0.1, 0.45, 1],
                ).createShader(rect),
                child: Text(
                  'In one place.',
                  textAlign: TextAlign.center,
                  style: headline.copyWith(
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _Rise(
          parent: intro,
          start: 0.25,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Text(
              'Buy and sell, find what you lost, plan your courses and catch every event.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: narrow ? 16 : 18,
                height: 1.6,
                color: _muted,
              ),
            ),
          ),
        ),
        const SizedBox(height: 40),
        _Rise(
          parent: intro,
          start: 0.35,
          child: narrow
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [primary, const SizedBox(height: 14), guest],
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [primary, const SizedBox(width: 14), guest],
                ),
        ),
        const SizedBox(height: 22),
        _Rise(
          parent: intro,
          start: 0.35,
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Use your '),
                TextSpan(
                  text: '@iisc.ac.in',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: _muted),
                ),
                const TextSpan(text: " email. We'll send you a one-time code."),
              ],
            ),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF94A3B8)),
          ),
        ),
      ],
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFBFDBFE).withValues(alpha: 0.8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _LiveDot(),
          const SizedBox(width: 9),
          Text(
            'Made for the IISc community',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _blueDark,
            ),
          ),
        ],
      ),
    );
  }
}

/// A green dot with a ring that keeps pinging outward.
class _LiveDot extends StatefulWidget {
  const _LiveDot();

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF10B981);
    return SizedBox(
      width: 8,
      height: 8,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = (_c.value / 0.75).clamp(0.0, 1.0);
          final ease = Curves.easeOut.transform(t);
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (_c.isAnimating)
                Transform.scale(
                  scale: 1 + 1.6 * ease,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: green.withValues(alpha: 1 - t),
                    ),
                  ),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, color: green),
                child: SizedBox.expand(),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  final double padding;
  final double width;

  const _Footer({required this.padding, required this.width});

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.inter(fontSize: 13, color: _muted);
    final narrow = width < 720;
    final place = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipOval(
          child: Container(
            color: Colors.white,
            width: 22,
            height: 22,
            child: Image.asset(_logo, fit: BoxFit.contain),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(child: Text('Indian Institute of Science, Bengaluru', style: style)),
      ],
    );
    final copyright = Text('© 2026 CampusHub', style: style);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Container(
          margin: EdgeInsets.symmetric(horizontal: padding),
          padding: const EdgeInsets.only(top: 20, bottom: 26),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: _line.withValues(alpha: 0.8))),
          ),
          child: narrow
              ? Column(children: [place, const SizedBox(height: 10), copyright])
              : Row(
                  children: [
                    place,
                    const Spacer(),
                    if (width >= 1040) ...[
                      for (final m in _modules.take(6))
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          child: Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: m.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(m.label, style: style),
                            ],
                          ),
                        ),
                      const Spacer(),
                    ],
                    copyright,
                  ],
                ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// The constellation
// ---------------------------------------------------------------------------------------------

class _Star {
  double x, y, vx, vy;
  final double r;
  _Star(this.x, this.y, this.vx, this.vy, this.r);
}

class _Pulse {
  final int module;
  double t = 0;
  _Pulse(this.module);
}

/// The moving state of the background, advanced by the screen's ticker.
class _Sky extends ChangeNotifier {
  final _rand = math.Random();
  Size _size = Size.zero;
  List<_Star> stars = [];
  final pulses = <_Pulse>[];
  double angle = -math.pi / 2 + 0.35; // rotation of the whole ring
  double timeMs = 0;
  Offset? mouse;
  bool still = false; // the system asked for reduced motion
  Duration _last = Duration.zero;
  double _sincePulse = 0;
  final _labels = <(int, bool), TextPainter>{};

  void step(Duration elapsed) {
    final dt = math.min((elapsed - _last).inMicroseconds / 1000.0, 50.0);
    _last = elapsed;
    if (still) return;
    timeMs += dt;
    angle += dt * 0.000022; // one lap every ~5 minutes
    for (final s in stars) {
      s.x += s.vx * dt / 16;
      s.y += s.vy * dt / 16;
      if (s.x < 0 || s.x > _size.width) s.vx = -s.vx;
      if (s.y < 0 || s.y > _size.height) s.vy = -s.vy;
    }
    _sincePulse += dt;
    if (_sincePulse > 900) {
      _sincePulse = 0;
      pulses.add(_Pulse(_rand.nextInt(_modules.length)));
    }
    for (final p in pulses) {
      p.t += dt / 2600;
    }
    pulses.removeWhere((p) => p.t >= 1);
    notifyListeners();
  }

  void setMouse(Offset? m) {
    mouse = m;
    if (still) notifyListeners();
  }

  void ensureSize(Size size) {
    if (size == _size) return;
    _size = size;
    final count = (size.width * size.height / 26000).clamp(0, 70).round();
    stars = List.generate(
      count,
      (_) => _Star(
        _rand.nextDouble() * size.width,
        _rand.nextDouble() * size.height,
        (_rand.nextDouble() - 0.5) * 0.18,
        (_rand.nextDouble() - 0.5) * 0.18,
        _rand.nextDouble() * 1.6 + 0.8,
      ),
    );
  }

  TextPainter label(int i, bool strong) => _labels.putIfAbsent(
        (i, strong),
        () => TextPainter(
          text: TextSpan(
            text: _modules[i].label,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: strong ? _modules[i].color : _ink2,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
      );

  void fontsLoaded() {
    _labels.clear();
    notifyListeners();
  }
}

class _SkyPainter extends CustomPainter {
  final _Sky sky;
  _SkyPainter(this.sky) : super(repaint: sky);

  static const _starLine = Color(0xFF64748B);
  static const _starDot = Color(0xFF94A3B8);

  @override
  void paint(Canvas canvas, Size size) {
    sky.ensureSize(size);
    final w = size.width, h = size.height;
    final compact = w < 760;
    final c = Offset(w / 2, h / 2);
    final rx = compact ? w * 0.46 : math.min(w * 0.41, 600.0);
    final ry = compact ? h * 0.40 : math.min(h * 0.37, 330.0);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final fill = Paint();

    // Orbit rings
    _dashedEllipse(canvas, c, rx, ry, stroke..color = _blue.withValues(alpha: 0.18));
    canvas.drawOval(
      Rect.fromCenter(center: c, width: rx * 2.32, height: ry * 2.4),
      stroke..color = _blue.withValues(alpha: 0.07),
    );

    // Ambient stars, the mesh between them, and threads to the cursor
    final mouse = sky.mouse;
    final stars = sky.stars;
    for (var i = 0; i < stars.length; i++) {
      final a = stars[i];
      for (var j = i + 1; j < stars.length; j++) {
        final b = stars[j];
        final d = math.sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y));
        if (d < 150) {
          stroke.color = _starLine.withValues(alpha: 0.12 * (1 - d / 150));
          canvas.drawLine(Offset(a.x, a.y), Offset(b.x, b.y), stroke);
        }
      }
      if (mouse != null) {
        final md = (Offset(a.x, a.y) - mouse).distance;
        if (md < 190) {
          stroke
            ..color = _blue.withValues(alpha: 0.32 * (1 - md / 190))
            ..strokeWidth = 1.1;
          canvas.drawLine(Offset(a.x, a.y), mouse, stroke);
          stroke.strokeWidth = 1;
        }
      }
      canvas.drawCircle(Offset(a.x, a.y), a.r, fill..color = _starDot.withValues(alpha: 0.55));
    }

    // Where each section sits on the ring, its label chip, and which one the cursor is on
    final pos = [
      for (var i = 0; i < _modules.length; i++)
        c +
            Offset(
              math.cos(sky.angle + i / _modules.length * 2 * math.pi) * rx,
              math.sin(sky.angle + i / _modules.length * 2 * math.pi) * ry,
            ),
    ];
    Rect chip(int i) {
      final tp = sky.label(i, false);
      final cw = tp.width + 22;
      const ch = 26.0;
      final p = pos[i];
      var left = p.dx < c.dx; // put the label on the outer side…
      if (!left && p.dx + 14 + cw > w - 12) left = true; // …unless it would run off the screen
      if (left && p.dx - 14 - cw < 12) left = false;
      return Rect.fromLTWH(left ? p.dx - 14 - cw : p.dx + 14, p.dy - ch / 2, cw, ch);
    }

    final chips = [for (var i = 0; i < pos.length; i++) chip(i)];
    var hovered = -1;
    if (mouse != null) {
      for (var i = 0; i < pos.length; i++) {
        if ((pos[i] - mouse).distance < 22 || (!compact && chips[i].contains(mouse))) {
          hovered = i;
        }
      }
    }

    // Spokes reach toward the hub and fade out before the headline
    for (var i = 0; i < pos.length; i++) {
      final strong = i == hovered;
      final color = _modules[i].color;
      final spoke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strong ? 1.6 : 1
        ..shader = ui.Gradient.linear(
          pos[i],
          c,
          [color.withValues(alpha: strong ? 0.55 : 0.22), color.withValues(alpha: 0)],
          [0, 0.6],
        );
      canvas.drawLine(pos[i], c, spoke);
    }

    // Neighbouring sections are linked along the ring
    stroke.color = _blue.withValues(alpha: 0.10);
    for (var i = 0; i < pos.length; i++) {
      canvas.drawLine(pos[i], pos[(i + 1) % pos.length], stroke);
    }

    // Pulses travel inward along a spoke
    for (final p in sky.pulses) {
      final color = _modules[p.module].color;
      final at = Offset.lerp(pos[p.module], c, p.t * 0.6)!;
      final alpha = math.sin(math.pi * p.t);
      canvas.drawCircle(at, 7, fill..color = color.withValues(alpha: 0.18 * alpha));
      canvas.drawCircle(at, 2.4, fill..color = color.withValues(alpha: 0.9 * alpha));
    }

    // Section dots and their label chips
    final breathe = sky.still ? 0.0 : math.sin(sky.timeMs / 900) * 1.5;
    for (var i = 0; i < pos.length; i++) {
      final m = _modules[i];
      final strong = i == hovered;
      final p = pos[i];
      canvas.drawCircle(
        p,
        (strong ? 19 : 14) + breathe,
        fill..color = m.color.withValues(alpha: strong ? 0.18 : 0.10),
      );
      canvas.drawCircle(p, 7.5, fill..color = Colors.white);
      canvas.drawCircle(p, 5, fill..color = m.color);
      if (compact) continue; // on phones the labels would sit on top of the headline

      final rr = RRect.fromRectAndRadius(chips[i], const Radius.circular(13));
      canvas.drawRRect(
        rr.shift(const Offset(0, 3)),
        Paint()
          ..color = _ink.withValues(alpha: 0.08)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawRRect(
        rr,
        fill..color = strong ? Colors.white : Colors.white.withValues(alpha: 0.88),
      );
      canvas.drawRRect(
        rr,
        stroke..color = strong ? m.color.withValues(alpha: 0.45) : _line.withValues(alpha: 0.95),
      );
      final tp = sky.label(i, strong);
      tp.paint(canvas, Offset(chips[i].left + 11, chips[i].center.dy - tp.height / 2));
    }
  }

  void _dashedEllipse(Canvas canvas, Offset c, double rx, double ry, Paint paint) {
    // Ramanujan's approximation of the perimeter, then a 3px dash every 10px.
    final h = math.pow(rx - ry, 2) / math.pow(rx + ry, 2);
    final perimeter = math.pi * (rx + ry) * (1 + 3 * h / (10 + math.sqrt(4 - 3 * h)));
    final n = (perimeter / 10).floor();
    final path = Path();
    for (var k = 0; k < n; k++) {
      final t0 = k / n * 2 * math.pi;
      final t1 = t0 + 0.3 * 2 * math.pi / n;
      path
        ..moveTo(c.dx + math.cos(t0) * rx, c.dy + math.sin(t0) * ry)
        ..lineTo(c.dx + math.cos(t1) * rx, c.dy + math.sin(t1) * ry);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.sky != sky;
}

/// A faint dot grid that fades out toward the centre.
class _DotsPainter extends CustomPainter {
  const _DotsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final hw = size.width / 2, hh = size.height / 2;
    for (var y = 13.0; y < size.height; y += 26) {
      for (var x = 13.0; x < size.width; x += 26) {
        final dx = (x - hw) / hw, dy = (y - hh) / hh;
        final e = math.sqrt(dx * dx + dy * dy) / math.sqrt2;
        final fade = ((e - 0.2) / 0.55).clamp(0.0, 1.0);
        if (fade == 0) continue;
        paint.color = _ink.withValues(alpha: 0.07 * fade);
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => false;
}

/// A soft light patch behind the text, plus faint blue and teal glows in opposite corners.
class _WashPainter extends CustomPainter {
  const _WashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final reach = 0.36 * math.sqrt(w * w + h * h);
    void glow(Offset at, Color color) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(at, reach, [color, color.withValues(alpha: 0)]),
      );
    }

    glow(Offset(w * 0.12, h * 0.08), _blue.withValues(alpha: 0.07));
    glow(Offset(w * 0.92, h * 0.96), const Color(0xFF0D9488).withValues(alpha: 0.07));

    canvas.save();
    canvas.translate(w / 2, h * 0.48);
    canvas.scale(w * 0.44, h * 0.38);
    canvas.drawCircle(
      Offset.zero,
      1,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          1,
          [_bg.withValues(alpha: 0.94), _bg.withValues(alpha: 0.6), _bg.withValues(alpha: 0)],
          [0, 0.55, 1],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WashPainter old) => false;
}
