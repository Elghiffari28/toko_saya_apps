import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/format.dart';

/// Muncul dengan fade + geser halus. Delay bertingkat lewat [index] (maks. 8 item pertama;
/// item setelahnya langsung tampil supaya scroll tidak terasa tertunda).
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  late final Animation<Offset> _slide =
      Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(_a);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.index >= 8) {
      _c.value = 1;
    } else if (widget.index == 0) {
      _c.forward();
    } else {
      _timer = Timer(Duration(milliseconds: widget.index * 45), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _a,
        child: SlideTransition(position: _slide, child: widget.child),
      );
}

/// Angka rupiah yang berhitung naik/turun dengan halus saat nilainya berubah.
class AnimatedMoney extends StatelessWidget {
  final int value;
  final TextStyle? style;
  final String prefix;
  const AnimatedMoney({super.key, required this.value, this.style, this.prefix = ''});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value.toDouble()),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text('$prefix${rp(v.round())}', style: style),
      );
}

/// Batang yang tumbuh dari bawah (untuk grafik).
class GrowBar extends StatelessWidget {
  final double height;
  final Color color;
  const GrowBar({super.key, required this.height, required this.color});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: math.max(0, height)),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (_, h, __) => Container(
          height: h,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        ),
      );
}
