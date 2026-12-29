import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis;

/// A physical edge, already resolved for the reading direction.
enum FoldBarEdge {
  bottom,
  left,
  right;

  /// The long axis of a bar on this edge.
  Axis get axis => this == bottom ? Axis.horizontal : Axis.vertical;

  /// What [bar], placed on this edge, leaves of [area].
  Rect beside(Rect bar, Rect area) => switch (this) {
    bottom => Rect.fromLTRB(area.left, area.top, area.right, bar.top),
    left => Rect.fromLTRB(
      math.max(area.left, bar.right),
      area.top,
      area.right,
      area.bottom,
    ),
    right => Rect.fromLTRB(
      area.left,
      area.top,
      math.min(area.right, bar.left),
      area.bottom,
    ),
  };
}

enum FoldHingeStatus { unknown, closed, partiallyOpen, fullyOpen }

/// Fold and camera geometry in logical pixels from the top left of the hosting
/// Flutter view, or of the pane around it.
@immutable
class FoldLayout {
  factory FoldLayout({
    required Size viewSize,
    FoldBarEdge barEdge = FoldBarEdge.bottom,
    FoldHingeStatus hingeStatus = FoldHingeStatus.unknown,
    Iterable<Rect> occlusions = const [],
    Iterable<Rect> divisions = const [],
  }) {
    if (!viewSize.isFinite || viewSize.width < 0 || viewSize.height < 0) {
      throw ArgumentError.value(viewSize, 'viewSize');
    }
    final view = Offset.zero & viewSize;
    final cuts = _clip(occlusions, view, allowLine: false);
    final folds = _clip(divisions, view, allowLine: true);
    return FoldLayout._(viewSize, barEdge, hingeStatus, cuts, folds, [
      for (final (regions, type, state) in [
        (cuts, DisplayFeatureType.cutout, DisplayFeatureState.unknown),
        (folds, DisplayFeatureType.fold, DisplayFeatureState.postureHalfOpened),
      ])
        for (final bounds in regions)
          DisplayFeature(bounds: bounds, type: type, state: state),
    ]);
  }

  const FoldLayout._(
    this.viewSize,
    this.barEdge,
    this.hingeStatus,
    this.occlusions,
    this.divisions,
    this.displayFeatures,
  );

  static const empty = FoldLayout._(
    Size.zero,
    FoldBarEdge.bottom,
    FoldHingeStatus.unknown,
    [],
    [],
    [],
  );

  final Size viewSize;
  final FoldBarEdge barEdge;
  final FoldHingeStatus hingeStatus;
  final List<Rect> occlusions;
  final List<Rect> divisions;

  /// The regions as Flutter describes them. MediaQuery compares this list by
  /// identity, so a layout keeps one.
  final List<DisplayFeature> displayFeatures;

  /// Flutter and UIKit can deliver new window dimensions on adjacent frames.
  bool _matches(Size size) =>
      (viewSize.width - size.width).abs() <= 1 &&
      (viewSize.height - size.height).abs() <= 1;

  /// Adds the display features Flutter reports, and drops regions measured at
  /// another view size. Their posture stands in for an unknown hinge status.
  FoldLayout forViewport(
    Size size, [
    List<DisplayFeature> features = const [],
  ]) {
    final matches = _matches(size);
    if (matches && features.isEmpty) return this;
    final cuts = [if (matches) ...occlusions];
    final folds = [if (matches) ...divisions];
    for (final DisplayFeature(:bounds, :type, :state) in features) {
      switch (type) {
        case DisplayFeatureType.cutout || DisplayFeatureType.unknown:
          cuts.add(bounds);
        // A fold divides nothing while flat. A hinge hides what is under it.
        case DisplayFeatureType.fold
            when state == DisplayFeatureState.postureFlat:
          break;
        case DisplayFeatureType.fold || DisplayFeatureType.hinge:
          if (!bounds.isEmpty ||
              state == DisplayFeatureState.postureHalfOpened) {
            folds.add(bounds);
          }
      }
    }
    final postures = {for (final feature in features) feature.state};
    final merged = FoldLayout(
      viewSize: size,
      barEdge: barEdge,
      hingeStatus: switch (hingeStatus) {
        FoldHingeStatus.unknown
            when postures.contains(DisplayFeatureState.postureHalfOpened) =>
          FoldHingeStatus.partiallyOpen,
        FoldHingeStatus.unknown
            when postures.contains(DisplayFeatureState.postureFlat) =>
          FoldHingeStatus.fullyOpen,
        _ => hingeStatus,
      },
      occlusions: cuts,
      divisions: folds,
    );
    return merged == this ? this : merged;
  }

  /// The same regions in the coordinates of [area], a part of this view.
  FoldLayout inside(Rect area) => FoldLayout(
    viewSize: area.size,
    barEdge: barEdge,
    hingeStatus: hingeStatus,
    occlusions: occlusions.map((r) => r.shift(-area.topLeft)),
    divisions: divisions.map((r) => r.shift(-area.topLeft)),
  );

  static List<Rect> _clip(
    Iterable<Rect> input,
    Rect view, {
    required bool allowLine,
  }) {
    if (view.isEmpty) return const [];
    final result = <Rect>{};
    for (final rect in input) {
      if (!rect.isFinite || rect.width < 0 || rect.height < 0) continue;
      // A line on the edge of the view overlaps nothing and divides nothing.
      if (view.overlaps(rect) &&
          (allowLine ? rect.longestSide > 0 : !rect.isEmpty)) {
        result.add(rect.intersect(view));
      }
    }
    final sorted = result.toList()
      ..sort((a, b) {
        final byTop = a.top.compareTo(b.top);
        if (byTop != 0) return byTop;
        final byLeft = a.left.compareTo(b.left);
        if (byLeft != 0) return byLeft;
        final byBottom = a.bottom.compareTo(b.bottom);
        return byBottom != 0 ? byBottom : a.right.compareTo(b.right);
      });
    return List.unmodifiable(sorted);
  }

  /// Splits [content] around the divisions that span it, ordered top to bottom,
  /// then left to right.
  List<Rect> panesIn(Rect content) {
    if (!content.isFinite || content.isEmpty) return const [];
    final columns = _gaps(content.left, content.right, [
      for (final r in divisions)
        if (r.top <= content.top && r.bottom >= content.bottom)
          (r.left, r.right),
    ]);
    final rows = _gaps(content.top, content.bottom, [
      for (final r in divisions)
        if (r.left <= content.left && r.right >= content.right)
          (r.top, r.bottom),
    ]);
    return [
      for (final (top, bottom) in rows)
        for (final (left, right) in columns)
          Rect.fromLTRB(left, top, right, bottom),
    ];
  }

  /// The maximal clear rectangles inside [pane]. They can overlap.
  List<Rect> clearRectsIn(Rect pane) {
    if (!pane.isFinite || pane.isEmpty) return const [];
    var regions = [pane];
    for (final obstacle in occlusions.followedBy(divisions)) {
      final next = <Rect>{};
      for (final r in regions) {
        if (obstacle.left >= r.right ||
            obstacle.right <= r.left ||
            obstacle.top >= r.bottom ||
            obstacle.bottom <= r.top) {
          next.add(r);
        } else {
          next.addAll(
            [
              Rect.fromLTRB(r.left, r.top, obstacle.left, r.bottom),
              Rect.fromLTRB(obstacle.right, r.top, r.right, r.bottom),
              Rect.fromLTRB(r.left, r.top, r.right, obstacle.top),
              Rect.fromLTRB(r.left, obstacle.bottom, r.right, r.bottom),
            ].where((part) => !part.isEmpty),
          );
        }
      }
      regions = [
        for (final r in next)
          if (!next.any((other) => other != r && other.intersect(r) == r)) r,
      ];
    }
    return regions;
  }

  /// The uninterrupted runs of [strip] along [axis].
  List<Rect> clearRunsIn(Rect strip, Axis axis) {
    if (!strip.isFinite || strip.isEmpty) return const [];
    final horizontal = axis == Axis.horizontal;
    final bands = <(double, double)>[];
    for (final r in occlusions.followedBy(divisions)) {
      if (r.right > strip.left &&
          r.left < strip.right &&
          r.bottom > strip.top &&
          r.top < strip.bottom) {
        bands.add(horizontal ? (r.left, r.right) : (r.top, r.bottom));
      }
    }
    return horizontal
        ? [
            for (final (l, r) in _gaps(strip.left, strip.right, bands))
              Rect.fromLTRB(l, strip.top, r, strip.bottom),
          ]
        : [
            for (final (t, b) in _gaps(strip.top, strip.bottom, bands))
              Rect.fromLTRB(strip.left, t, strip.right, b),
          ];
  }

  /// The longest clear run for a bar of [thickness] on [edge], or null when
  /// none reaches [minimumLength]. [viewport] excludes the keyboard, and
  /// [safeArea] also excludes edge insets.
  Rect? navigationBarIn(
    Rect viewport,
    Rect safeArea, {
    required double thickness,
    double minimumLength = 0,
    FoldBarEdge? edge,
  }) {
    final safe = safeArea.intersect(viewport);
    if (safe.isEmpty || thickness <= 0) return null;
    final placement = edge ?? barEdge;
    final axis = placement.axis;
    Rect? longest(Rect strip) {
      double length(Rect r) => axis == Axis.horizontal ? r.width : r.height;
      Rect? best;
      for (final run in clearRunsIn(strip, axis)) {
        if (length(run) >= minimumLength &&
            (best == null || length(run) > length(best))) {
          best = run;
        }
      }
      return best;
    }

    if (placement == FoldBarEdge.bottom) {
      return longest(
        Rect.fromLTRB(
          safe.left,
          math.max(safe.top, safe.bottom - thickness),
          safe.right,
          safe.bottom,
        ),
      );
    }

    final left = placement == FoldBarEdge.left;
    Rect strip(Rect area, double width) => Rect.fromLTRB(
      left ? area.left : math.max(area.left, area.right - width),
      safe.top,
      left ? math.min(area.right, area.left + width) : area.right,
      safe.bottom,
    );
    final inset = left
        ? safe.left - viewport.left
        : viewport.right - safe.right;
    if (inset > 0 &&
        occlusions.any(
          (r) => left
              ? r.left <= viewport.left && r.right >= safe.left
              : r.right >= viewport.right && r.left <= safe.right,
        )) {
      final outer = longest(strip(viewport, math.max(thickness, inset)));
      if (outer != null) return outer;
    }
    return longest(strip(safe, thickness));
  }

  static List<(double, double)> _gaps(
    double start,
    double end,
    List<(double, double)> bands,
  ) {
    bands.sort((a, b) => a.$1.compareTo(b.$1));
    final gaps = <(double, double)>[];
    var cursor = start;
    for (final (low, high) in bands) {
      if (low >= end) break;
      if (low > cursor) gaps.add((cursor, low));
      cursor = math.max(cursor, high);
    }
    if (cursor < end) gaps.add((cursor, end));
    return gaps;
  }

  @override
  bool operator ==(Object other) =>
      other is FoldLayout &&
      viewSize == other.viewSize &&
      barEdge == other.barEdge &&
      hingeStatus == other.hingeStatus &&
      listEquals(occlusions, other.occlusions) &&
      listEquals(divisions, other.divisions);

  @override
  int get hashCode => Object.hash(
    viewSize,
    barEdge,
    hingeStatus,
    Object.hashAll(occlusions),
    Object.hashAll(divisions),
  );
}
