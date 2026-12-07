import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'city_logo.dart';

Duration cityDuration(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero : Duration(milliseconds: ms);

/// Small frosted surface; keep blur clipped to its own bounds.
class CityGlass extends StatelessWidget {
  const CityGlass({super.key, required this.child, this.radius = 18});
  final Widget child;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface.withValues(alpha: .86),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: c.outlineVariant.withValues(alpha: .8)),
          ),
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    );
  }
}

/// A finite entrance animation, not a constantly running ticker.
class CityReveal extends StatelessWidget {
  const CityReveal({super.key, required this.child, this.ms = 420});
  final Widget child;
  final int ms;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: cityDuration(context, ms),
    tween: Tween(begin: 0, end: 1),
    curve: Curves.easeOutCubic,
    builder: (_, value, child) => Opacity(
      opacity: value,
      child: Transform.translate(offset: Offset(0, 12 * (1-value)), child: child),
    ),
    child: child,
  );
}

/// Shimmer shown only while an image is waiting for its first decoded frame.
class CitySkeleton extends StatefulWidget {
  const CitySkeleton({super.key});
  @override State<CitySkeleton> createState() => _CitySkeletonState();
}
class _CitySkeletonState extends State<CitySkeleton>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this,
      duration: const Duration(milliseconds: 1100));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context)) {
      _motion.stop();
      _motion.value = .5;
    } else if (!_motion.isAnimating) {
      _motion.repeat(reverse: true);
    }
  }
  @override void dispose() { _motion.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return AnimatedBuilder(animation: _motion, builder: (_, __) =>
      ColoredBox(color: Color.lerp(c.surfaceContainerLow, c.primaryContainer,
        .15 + _motion.value * .45)!));
  }
}

/// Moves only the painted image, not the scroll layout or overlay text.
class CityParallax extends StatelessWidget {
  const CityParallax({super.key, required this.controller, required this.child});
  final ScrollController controller;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return ClipRect(child: AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (_, child) {
        final offset = controller.hasClients
            ? (controller.offset * .12).clamp(0.0, 24.0).toDouble() : 0.0;
        return Transform.translate(offset: Offset(0, offset),
          child: Transform.scale(scale: 1.24, child: child));
      },
    ));
  }
}

class CityDetailRoute<T> extends PageRouteBuilder<T> {
  CityDetailRoute({required WidgetBuilder builder, required bool reduced})
    : super(
      transitionDuration: reduced ? Duration.zero : const Duration(milliseconds: 420),
      reverseTransitionDuration: reduced ? Duration.zero : const Duration(milliseconds: 240),
      pageBuilder: (context, _, __) => builder(context),
      transitionsBuilder: (_, animation, __, child) {
        final curve = animation.drive(CurveTween(curve: Curves.easeOutCubic));
        return FadeTransition(opacity: curve,
          child: SlideTransition(position: curve.drive(Tween(
            begin: const Offset(0, .055), end: Offset.zero)), child: ScaleTransition(
              scale:curve.drive(Tween<double>(begin:.975,end:1)),child:child)));
      },
    );
}

/// One short animation for the selected marker, not thousands of map points.
class CitySelectedPin extends StatelessWidget {
  const CitySelectedPin({super.key, required this.child, this.animate = true});
  final Widget child;
  final bool animate;
  @override Widget build(BuildContext context) => !animate ? child : TweenAnimationBuilder<double>(
    duration: cityDuration(context, 320),
    tween: Tween(begin: .8, end: 1),
    curve: Curves.easeOutBack,
    builder: (_, v, child) => Transform.scale(scale: v, child: child),
    child: child,
  );
}

class CityConfetti extends StatelessWidget {
  const CityConfetti({super.key});
  @override Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return IgnorePointer(child: RepaintBoundary(child: TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 1250), tween: Tween(begin: 0, end: 1),
      builder: (_, value, __) => CustomPaint(
        painter: _ConfettiPainter(value), child: const SizedBox.expand()),
    )));
  }
}
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);
  final double t;
  static const palette = [Color(0xff7560f0), Color(0xffffb86b),
    Color(0xff45c9a1), Color(0xffec78aa), Color(0xff5fa9ff)];
  @override void paint(Canvas canvas, Size size) {
    final random = math.Random(42);
    for (int i = 0; i < 48; i++) {
      final x = size.width * (.12 + .76 * random.nextDouble());
      final fall = 90 + random.nextDouble() * 210;
      final dx = (random.nextDouble() - .5) * 130;
      final opacity = ((1-t)*2).clamp(0.0,1.0).toDouble();
      final p = Paint()..color = palette[i % palette.length].withValues(alpha: opacity);
      canvas.save();
      canvas.translate(x + dx*t, -18 + fall*t);
      canvas.rotate(i + t*6);
      canvas.drawRRect(RRect.fromRectAndRadius(
        const Rect.fromLTWH(-3,-6,6,12), const Radius.circular(2)), p);
      canvas.restore();
    }
  }
  @override bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => oldDelegate.t != t;
}

/// Count-up starts from the last rendered value when the statistic changes.
class CityCount extends StatelessWidget {
  const CityCount({super.key, required this.value, required this.style});
  final int value;
  final TextStyle style;
  @override Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: cityDuration(context, 480), curve: Curves.easeOutCubic,
    tween: Tween(begin: 0, end: value.toDouble()),
    builder: (_, n, __) => Text(n.round().toString(), style: style),
  );
}

/// Animated brand screen that disappears once its one-shot timeline completes.
class CitySplash extends StatelessWidget {
  const CitySplash({super.key});
  @override Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      builder: (_, t, __) {
        if (t >= 1) return const SizedBox.shrink();
        final opacity = t < .65 ? 1.0 : ((1-t)/.35).clamp(0.0,1.0).toDouble();
        final scale = .84 + .16 * Curves.easeOutCubic.transform((t*2).clamp(0.0,1.0).toDouble());
        return IgnorePointer(child: ExcludeSemantics(child: Opacity(
          opacity: opacity,
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [c.primaryContainer,c.surface,c.surfaceContainerLow])),
            child: Center(child: Transform.scale(scale: scale,child: Column(
              mainAxisSize: MainAxisSize.min,children: [
                Container(width: 86,height: 86,
                  decoration: BoxDecoration(color:c.primary,
                    borderRadius: BorderRadius.circular(27),
                    boxShadow: [BoxShadow(color:c.primary.withValues(alpha:.25),
                      blurRadius: 26,offset: const Offset(0,10))]),
                  child: const CityLogo(size:86)),
                const SizedBox(height:18),
                Text('CityWay',style:TextStyle(fontSize:36,fontWeight:FontWeight.w900,
                  color:c.onSurface,letterSpacing:-1.3)),
                const SizedBox(height:6),
                Text('АЛМАТЫ · ТВОЙ ГОРОД',style:TextStyle(fontSize:11,
                  fontWeight:FontWeight.w700,letterSpacing:2,color:c.primary)),
              ],
            ))),
          ),
        )));
      },
    );
  }
}

/// GSAP-inspired stagger: each lazily built list item enters with a bounded delay.
/// No timers, no looping controllers and no changes to scroll layout.
class CityStagger extends StatelessWidget {
  const CityStagger({super.key,required this.child,this.index=0});
  final Widget child;
  final int index;
  @override Widget build(BuildContext context){
    if(MediaQuery.disableAnimationsOf(context))return child;
    final delay=(index%5)*55;
    return TweenAnimationBuilder<double>(
      duration:Duration(milliseconds:420+delay),
      tween:Tween(begin:0,end:1),
      builder:(_,t,child){
        final progress=((t*(420+delay)-delay)/420).clamp(0.0,1.0).toDouble();
        final eased=Curves.easeOutCubic.transform(progress);
        return Opacity(opacity:eased,child:Transform.translate(
          offset:Offset(0,22*(1-eased)),child:Transform.scale(
            scale:.96+.04*eased,child:child)));
      },child:child);
  }
}

/// Press response preserves the original child's gestures and accessibility.
class CityPressMotion extends StatefulWidget {
  const CityPressMotion({super.key,required this.child});
  final Widget child;
  @override State<CityPressMotion> createState()=>_CityPressMotionState();
}
class _CityPressMotionState extends State<CityPressMotion>{
  bool pressed=false;
  void update(bool value){if(mounted&&pressed!=value)setState(()=>pressed=value);}
  @override Widget build(BuildContext context)=>Listener(
    onPointerDown:(_)=>update(true),onPointerUp:(_)=>update(false),
    onPointerCancel:(_)=>update(false),
    child:AnimatedScale(scale:pressed && !MediaQuery.disableAnimationsOf(context) ? .96 : 1.0,
      duration:cityDuration(context,pressed?95:270),
      curve:pressed?Curves.easeOut:Curves.easeOutBack,child:widget.child));
}

/// One-shot stamp impression: impact, overshoot and settle.
class CityStampMotion extends StatelessWidget{
  const CityStampMotion({super.key,required this.child});
  final Widget child;
  @override Widget build(BuildContext context){
    if(MediaQuery.disableAnimationsOf(context))return child;
    return TweenAnimationBuilder<double>(duration:const Duration(milliseconds:480),
      tween:Tween(begin:0,end:1),builder:(_,t,child){
        final scale=1+.45*(1-Curves.easeOutBack.transform(t));
        return Opacity(opacity:(t*4).clamp(0.0,1.0).toDouble(),
          child:Transform.rotate(angle:-.13*(1-t),child:Transform.scale(scale:scale,child:child)));
      },child:child);
  }
}
