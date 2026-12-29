import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import 'scope.dart';

/// Fades and blurs [child] as the phone shuts, and brings it back as the phone
/// opens. While no fold crosses the window, [child] stays as it is.
class FoldTransition extends StatelessWidget {
  const FoldTransition({
    super.key,
    this.opacity = 0,
    this.blur = 20,
    this.curve = const Interval(0, 0.5),
    required this.child,
  });

  /// The opacity and blur radius once the phone is shut.
  final double opacity, blur;

  /// Maps [FoldLayoutScope.flatnessOf] to the effect. By default the effect
  /// ends half open, so [child] stays clear on a phone propped up like a book.
  final Curve curve;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shown = FoldLayoutScope.flatnessOf(context)
        .drive(CurveTween(curve: curve));
    return FadeTransition(
      opacity: shown.drive(Tween(begin: opacity, end: 1)),
      child: AnimatedBuilder(
        animation: shown,
        child: child,
        builder: (context, child) {
          final sigma = blur * (1 - shown.value);
          return ImageFiltered(
            enabled: sigma > 0,
            imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: child,
          );
        },
      ),
    );
  }
}

/// Turns the hinge angle into an animation for the widgets below.
class HingeScope extends StatefulWidget {
  const HingeScope({
    super.key,
    required this.angle,
    required this.flat,
    required this.child,
  });

  final ValueListenable<double?> angle;

  /// Whether the hinge is open as far as it goes.
  final bool flat;
  final Widget child;

  @override
  State<HingeScope> createState() => HingeState();
}

class HingeState extends State<HingeScope> with SingleTickerProviderStateMixin {
  AnimationController? _flatness;
  late _Spring _spring;
  late double? _angle = widget.angle.value;

  /// Follows the hinge from its first use, so an app without effects schedules
  /// no frames for it.
  Animation<double> get flatness =>
      _flatness ??= AnimationController(vsync: this, value: _target);

  double get _target => widget.flat ? 1 : ((_angle ?? 180) / 180).clamp(0, 1);

  void _follow() {
    final moved = _angle != null && widget.angle.value != null;
    _angle = widget.angle.value;
    final flatness = _flatness;
    if (flatness == null) return;
    if (!moved) {
      // The window came to the fold or left it.
      flatness.value = _target;
    } else if (flatness.isAnimating) {
      _spring.target = _target;
    } else if (flatness.value != _target) {
      _spring = _Spring(flatness.value, _target);
      flatness.animateWith(_spring);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.angle.addListener(_follow);
  }

  @override
  void didUpdateWidget(HingeScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.angle == oldWidget.angle && widget.flat == oldWidget.flat) {
      return;
    }
    oldWidget.angle.removeListener(_follow);
    widget.angle.addListener(_follow);
    _follow();
  }

  @override
  void dispose() {
    widget.angle.removeListener(_follow);
    _flatness?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      HingeData(this, widget.angle, widget.child);
}

class HingeData extends InheritedWidget {
  const HingeData(this.state, this.angle, Widget child, {super.key})
    : super(child: child);

  final HingeState state;
  final ValueListenable<double?> angle;

  @override
  bool updateShouldNotify(HingeData oldWidget) => angle != oldWidget.angle;
}

/// A spring towards [target], which can move while it runs. Restarting the
/// animation for each angle would hold it still instead: the first frame of a
/// run moves nothing.
class _Spring extends Simulation {
  _Spring(this._position, this.target);

  static final _description = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 200),
  );

  double target;
  double _position, _velocity = 0, _time = 0;

  @override
  double x(double time) {
    final step = SpringSimulation(
      _description,
      _position,
      target,
      _velocity,
      snapToEnd: true,
    );
    final elapsed = time - _time;
    _time = time;
    _velocity = step.dx(elapsed);
    return _position = step.x(elapsed);
  }

  @override
  double dx(double time) => _velocity;

  @override
  bool isDone(double time) => _position == target && _velocity == 0;
}
