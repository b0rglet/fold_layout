import 'package:flutter/widgets.dart';

import 'layout.dart';
import 'scope.dart';

/// A part of the view in a [Stack]. Its content sees only the insets, cameras
/// and folds inside [rect], so the routes of a navigator in it fit the pane.
class FoldPane extends StatelessWidget {
  const FoldPane({super.key, required this.rect, required this.child});

  final Rect rect;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final layout = FoldLayoutScope.of(context).inside(rect);
    return Positioned.fromRect(
      rect: rect,
      child: LayoutData(
        layout,
        // Keyboard frames rebuild only this part, so the features stay put.
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .removeDisplayFeatures(rect)
                .copyWith(
                  size: rect.size,
                  displayFeatures: layout.displayFeatures,
                ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Lays [first] and [second] out on either side of a fold, or with [flat]
/// where none crosses the view. Both keep their state. Give it the whole view
/// or a [FoldPane].
class FoldPanes extends StatefulWidget {
  const FoldPanes({
    super.key,
    required this.first,
    required this.second,
    required this.flat,
  });

  final Widget first;
  final Widget second;
  final Widget Function(BuildContext context, Widget first, Widget second) flat;

  @override
  State<FoldPanes> createState() => _FoldPanesState();
}

class _FoldPanesState extends State<FoldPanes> {
  final _first = GlobalKey(), _second = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final layout = FoldLayoutScope.of(context);
    var first = KeyedSubtree(key: _first, child: widget.first);
    var second = KeyedSubtree(key: _second, child: widget.second);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final panes = layout.forViewport(size).panesIn(Offset.zero & size);
        if (panes.length < 2) return widget.flat(context, first, second);
        final [a, b, ...] = panes;
        final swap =
            a.top == b.top && Directionality.of(context) == TextDirection.rtl;
        return Stack(
          alignment: Alignment.topLeft,
          children: [
            FoldPane(rect: swap ? b : a, child: first),
            FoldPane(rect: swap ? a : b, child: second),
          ],
        );
      },
    );
  }
}

/// Places an app-owned bar on the edge the system prefers, with [body] beside
/// it. At the side, the bar is clear of cameras and folds, as in the strip
/// below the status area of an iPhone Duo. At the bottom, it spans the view.
/// Give it the whole view: both parts get the insets they touch.
class FoldBarLayout extends StatelessWidget {
  const FoldBarLayout({
    super.key,
    this.thickness = 50,
    required this.body,
    required this.barBuilder,
  });

  /// Without the safe area. A bar in a wider strip fills the strip.
  final double thickness;
  final Widget body;

  /// Receives the bar's long axis.
  final Widget Function(BuildContext context, Axis axis) barBuilder;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.viewPaddingOf(context);
    final regions = FoldLayoutScope.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final view = Offset.zero & constraints.biggest;
        final layout = regions.forViewport(view.size);
        final edge = layout.barEdge;
        var bar = layout.navigationBarIn(
          view,
          padding.deflateRect(view),
          thickness: thickness,
        );
        // A bottom bar draws behind the home indicator.
        if (bar != null && edge == FoldBarEdge.bottom) {
          bar = Rect.fromLTRB(view.left, bar.top, view.right, view.bottom);
        }
        return Stack(
          alignment: Alignment.topLeft,
          children: [
            FoldPane(
              rect: bar == null ? view : edge.beside(bar, view),
              child: body,
            ),
            if (bar != null)
              FoldPane(
                rect: bar,
                child: Builder(
                  builder: (context) => barBuilder(context, edge.axis),
                ),
              ),
          ],
        );
      },
    );
  }
}
