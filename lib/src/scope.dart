import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'hinge.dart';
import 'layout.dart';

/// Provides the current [FoldLayout] to descendants: the platform's regions and
/// those Flutter reports. [source] and [hingeAngle] replace the platform's
/// readings, for tests and previews.
///
/// Where Flutter reports no display features, the scope publishes the layout's
/// regions in [MediaQuery]. Above the navigator, that keeps Flutter's own
/// dialogs and sheets on one side of a fold.
///
/// Inside another scope, a scope without readings of its own changes nothing,
/// so a test can wrap a whole app that has one.
class FoldLayoutScope extends StatelessWidget {
  const FoldLayoutScope({
    super.key,
    this.source,
    this.hingeAngle,
    required this.child,
  });

  final ValueListenable<FoldLayout>? source;
  final ValueListenable<double?>? hingeAngle;
  final Widget child;

  /// Without a scope, holds just the regions Flutter reports.
  static FoldLayout of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LayoutData>()?.layout ??
      FoldLayout.empty.forViewport(
        MediaQuery.sizeOf(context),
        MediaQuery.displayFeaturesOf(context),
      );

  /// The center of the widget at [context] in view coordinates. As an
  /// `anchorPoint`, it opens a dialog in the pane of that widget.
  static Offset? anchorOf(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final point = box.localToGlobal(box.size.center(Offset.zero));
    return point.isFinite ? point : null;
  }

  /// How flat the window is, for effects that follow the fold: 1 while flat,
  /// 0.5 at a right angle, 0 when shut. It stays 1 where no fold crosses the
  /// window, as on the outer screen and on other devices.
  static Animation<double> flatnessOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HingeData>()?.state.flatness ??
      kAlwaysCompleteAnimation;

  /// The hinge angle in degrees as iOS reports it, from 0 when shut to 180, or
  /// null while no fold crosses the window. iOS picks the rate and the steps,
  /// so lay out from [of] and animate with [flatnessOf].
  static ValueListenable<double?> hingeAngleOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HingeData>()?.angle ??
      _platformLayout.hingeAngle;

  @override
  Widget build(BuildContext context) {
    if (source == null &&
        hingeAngle == null &&
        context.getInheritedWidgetOfExactType<LayoutData>() != null) {
      return child;
    }
    return ValueListenableBuilder<FoldLayout>(
      valueListenable: source ?? _platformLayout,
      child: child,
      builder: (context, platform, child) {
        final media = MediaQuery.of(context);
        final layout = platform.forViewport(media.size, media.displayFeatures);
        final publish =
            media.displayFeatures.isEmpty && layout.displayFeatures.isNotEmpty;
        // The tree keeps one shape, so a new layout rebuilds nothing below.
        return LayoutData(
          layout,
          MediaQuery(
            data: publish
                ? media.copyWith(displayFeatures: layout.displayFeatures)
                : media,
            child: HingeScope(
              angle: hingeAngle ?? _platformLayout.hingeAngle,
              flat: layout.hingeStatus == FoldHingeStatus.fullyOpen,
              child: child!,
            ),
          ),
        );
      },
    );
  }
}

class LayoutData extends InheritedWidget {
  const LayoutData(this.layout, Widget child, {super.key})
    : super(child: child);
  final FoldLayout layout;

  @override
  bool updateShouldNotify(LayoutData oldWidget) => layout != oldWidget.layout;
}

final _platformLayout = _PlatformLayout();

class _PlatformLayout extends ChangeNotifier
    implements ValueListenable<FoldLayout> {
  static const _channel = EventChannel('fold_layout/layout');
  final hingeAngle = ValueNotifier<double?>(null);
  StreamSubscription<dynamic>? _events;

  @override
  FoldLayout get value => _value;
  FoldLayout _value = FoldLayout.empty;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      _events ??= _channel.receiveBroadcastStream().listen(
        _onEvent,
        onError: (Object error, StackTrace stack) {
          _update(FoldLayout.empty);
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'fold_layout',
            ),
          );
        },
      );
    }
  }

  void _onEvent(dynamic event) {
    if (event is num?) {
      hingeAngle.value = event?.toDouble();
      return;
    }
    final data = event as Map<Object?, Object?>;
    _update(
      FoldLayout(
        viewSize: Size(
          (data['width'] as num).toDouble(),
          (data['height'] as num).toDouble(),
        ),
        barEdge: FoldBarEdge.values.byName(data['barEdge'] as String),
        hingeStatus: FoldHingeStatus.values.byName(
          data['hingeStatus'] as String? ?? 'unknown',
        ),
        occlusions: _rects(data['occlusions']),
        divisions: _rects(data['divisions']),
      ),
    );
  }

  static Iterable<Rect> _rects(Object? raw) sync* {
    for (final item in raw as List<Object?>) {
      final coords = (item as List<Object?>).cast<num>();
      yield Rect.fromLTWH(
        coords[0].toDouble(),
        coords[1].toDouble(),
        coords[2].toDouble(),
        coords[3].toDouble(),
      );
    }
  }

  void _update(FoldLayout next) {
    if (next == _value) return;
    _value = next;
    notifyListeners();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) {
      unawaited(_events?.cancel());
      _events = null;
      _value = FoldLayout.empty;
      hingeAngle.value = null;
    }
  }
}
