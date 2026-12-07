import 'package:flutter/material.dart';

// Tone-map the actual OSM tiles: geography, labels and interactions remain intact.
const lightMapMatrix = <double>[
  .25,.44,.10,0,48,
  .24,.43,.10,0,49,
  .23,.42,.12,0,64,
  0,0,0,1,0,
];
const darkMapMatrix = <double>[
  -.14,-.23,-.06,0,139,
  -.14,-.23,-.06,0,145,
  -.14,-.23,-.06,0,167,
  0,0,0,1,0,
];

/// Keep every tab mounted (including the map and scroll controllers) while
/// animating only the visible page when navigation changes.
class CityTabMotion extends StatefulWidget {
  const CityTabMotion({super.key, required this.index, required this.children});
  final int index;
  final List<Widget> children;

  @override
  State<CityTabMotion> createState() => _CityTabMotionState();
}

class _CityTabMotionState extends State<CityTabMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 280), value: 1,
  );
  late final Animation<double> _curve =
      _controller.drive(CurveTween(curve: Curves.easeOutCubic));
  late final Animation<double> _fade =
      _curve.drive(Tween<double>(begin: .78, end: 1));
  late final Animation<Offset> _slide = _curve.drive(
    Tween<Offset>(begin: const Offset(0, .014), end: Offset.zero),
  );

  @override
  void didUpdateWidget(covariant CityTabMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stack = IndexedStack(index: widget.index, children: [
      for (int i = 0; i < widget.children.length; i++)
        TickerMode(enabled: i == widget.index, child: widget.children[i]),
    ]);
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: stack),
    );
  }
}

/// Small, accessible scale and cross-fade for changes to a control icon.
class CityMotionIcon extends StatelessWidget {
  const CityMotionIcon({super.key, required this.icon, this.color, this.size});
  final IconData icon;
  final Color? color;
  final double? size;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero : const Duration(milliseconds: 180),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeIn,
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeInOut)),
      child: ScaleTransition(
        scale: animation.drive(Tween<double>(begin: .75, end: 1)),
        child: child,
      ),
    ),
    child: Icon(icon, key: ValueKey(icon), color: color, size: size),
  );
}

/// Compact capsule with keyboard focus, ripple and animated selection.
class CityChip extends StatelessWidget {
  const CityChip({super.key, required this.label, required this.onTap,
    this.icon, this.selected = false, this.secondary = false});
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool selected, secondary;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero : const Duration(milliseconds: 220);
    final background = selected
        ? (secondary ? c.primaryContainer : c.primary)
        : (secondary ? c.surfaceContainerLow : c.surface);
    final foreground = selected
        ? (secondary ? c.onPrimaryContainer : c.onPrimary) : c.onSurface;
    return Semantics(button: true, selected: selected, child: SizedBox(
      height: 38,
      child: Center(child: AnimatedContainer(
        duration: duration, curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: background, borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? background : c.outlineVariant),
          boxShadow: selected && !secondary ? [
            BoxShadow(color: c.primary.withValues(alpha: .18),
                blurRadius: 8, offset: const Offset(0, 3)),
          ] : null,
        ),
        child: Material(type: MaterialType.transparency, child: InkWell(
          onTap: onTap, borderRadius: BorderRadius.circular(99),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: selected ? foreground : c.primary),
                const SizedBox(width: 5),
              ],
              AnimatedDefaultTextStyle(
                duration: duration,
                style: TextStyle(fontSize: secondary ? 11 : 12,
                    fontWeight: FontWeight.w700, height: 1.33, color: foreground),
                child: Text(label),
              ),
            ]),
          ),
        )),
      )),
    ));
  }
}

class CityGallery extends StatefulWidget {
  const CityGallery({super.key, required this.keys, required this.image,
    required this.badge});
  final List<String> keys;
  final Widget Function(String key, double height, double radius) image;
  final Widget badge;
  @override
  State<CityGallery> createState() => _CityGalleryState();
}

class _CityGalleryState extends State<CityGallery> {
  final _pages = PageController();
  int index = 0;

  @override
  void didUpdateWidget(covariant CityGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (index >= widget.keys.length) {
      index = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients) _pages.jumpToPage(0);
      });
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (!_pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(i);
    } else {
      _pages.animateToPage(i, duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.keys.isEmpty) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero : const Duration(milliseconds: 180);
    return Column(children: [
      Container(
        height: 240, clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.outlineVariant)),
        child: Stack(children: [
          Positioned.fill(child: PageView.builder(
            controller: _pages,
            itemCount: widget.keys.length,
            onPageChanged: (i) => setState(() => index = i),
            itemBuilder: (_, i) => widget.image(widget.keys[i], 240, 23),
          )),
          Positioned(left: 12, bottom: 12, child: Container(
            padding: const EdgeInsets.fromLTRB(4, 2, 8, 2),
            decoration: BoxDecoration(color: c.surface,
                borderRadius: BorderRadius.circular(99)),
            child: widget.badge,
          )),
          if (widget.keys.length > 1) Positioned(top: 12, right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: const Color(0xb3192033),
                  borderRadius: BorderRadius.circular(99)),
              child: Text('${index + 1} / ${widget.keys.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ),
      if (widget.keys.length > 1) ...[
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (int i = 0; i < widget.keys.length; i++)
            AnimatedContainer(
              duration: duration, curve: Curves.easeOutCubic,
              width: i == index ? 22 : 7, height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: i == index ? c.primary : c.outlineVariant,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (int i = 0; i < widget.keys.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: Semantics(
              key: ValueKey('city-gallery-thumbnail-$i'),
              container: true, excludeSemantics: true,
              button: true, selected: i == index,
              label: 'Иллюстрация ${i + 1}',
              onTap: () => _select(i),
              child: InkWell(onTap: () => _select(i), excludeFromSemantics: true,
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: duration, padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    border: Border.all(color: i == index ? c.primary : c.outlineVariant,
                        width: i == index ? 2 : 1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: widget.image(widget.keys[i], 64, 8),
                ),
              ),
            )),
          ],
        ]),
      ],
    ]);
  }
}
