import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'layout.dart';

/// Provides the current [FoldLayout] to descendants. [source] replaces the
/// platform reading.
class FoldLayoutScope extends StatelessWidget {
  const FoldLayoutScope({super.key, this.source, required this.child});

  final ValueListenable<FoldLayout>? source;
  final Widget child;

  static FoldLayout of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LayoutData>()?.layout ??
      FoldLayout.empty;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<FoldLayout>(
    valueListenable: source ?? _platformLayout,
    child: child,
    builder: (context, layout, child) => _LayoutData(layout, child!),
  );
}

class _LayoutData extends InheritedWidget {
  const _LayoutData(this.layout, Widget child) : super(child: child);
  final FoldLayout layout;

  @override
  bool updateShouldNotify(_LayoutData oldWidget) => layout != oldWidget.layout;
}

final _platformLayout = _PlatformLayout();

class _PlatformLayout extends ChangeNotifier
    implements ValueListenable<FoldLayout> {
  static const _channel = EventChannel('fold_layout/layout');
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
    final data = event as Map<Object?, Object?>;
    _update(
      FoldLayout(
        viewSize: Size(
          (data['width'] as num).toDouble(),
          (data['height'] as num).toDouble(),
        ),
        supportsReservedRegions: data['supported'] as bool,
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
    }
  }
}
