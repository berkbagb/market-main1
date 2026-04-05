import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

class AnimatedCounter extends ImplicitlyAnimatedWidget {
  final double value;
  final int decimals;
  final String suffix;
  final TextStyle? style;

  const AnimatedCounter({
    super.key,
    required this.value,
    this.decimals = 0,
    this.suffix = '',
    this.style,
    super.curve = Curves.easeOut,
    super.duration = const Duration(milliseconds: 500),
  });

  @override
  AnimatedWidgetBaseState<AnimatedCounter> createState() =>
      _AnimatedCounterState();
}

class _AnimatedCounterState extends AnimatedWidgetBaseState<AnimatedCounter> {
  Tween<double>? _counter;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _counter =
        visitor(
              _counter,
              widget.value,
              (dynamic value) => Tween<double>(begin: value as double),
            )
            as Tween<double>?;
  }

  @override
  Widget build(BuildContext context) {
    // ImplicitlyAnimatedWidget tarafından sağlanan 'animation' nesnesi kullanılır
    final double animatedValue = _counter?.evaluate(animation) ?? widget.value;

    return Text(
      '${animatedValue.toStringAsFixed(widget.decimals)}${widget.suffix}',
      style:
          widget.style ??
          const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 28,
            color: Colors.white,
          ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('value', widget.value));
  }
}
