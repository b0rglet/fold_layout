import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'layout.dart';
import 'scope.dart';

const _cover = Size(466, 678), _inner = Size(951, 669);
const _leftBars = EdgeInsets.only(left: 84, bottom: 34);
const _rightBars = EdgeInsets.only(right: 84, bottom: 34);
const _topBars = EdgeInsets.only(top: 82, bottom: 34);
const _sideStatus = Rect.fromLTWH(867, 0, 84, 120);
const _topStatus = Rect.fromLTWH(535, 0, 134, 82);

/// A device posture for widget tests: the [layout] the platform reports there
/// and the safe-area [padding].
///
/// The iPhone Duo poses hold the values its simulator reports on iOS 27.1. The
/// status area is a few points larger on iOS 27.2.
class FoldPose {
  const FoldPose({required this.layout, this.padding = EdgeInsets.zero});

  FoldPose._duo(
    Size size,
    this.padding,
    FoldBarEdge edge,
    FoldHingeStatus hinge, {
    List<Rect> occlusions = const [],
    List<Rect> divisions = const [],
  }) : layout = FoldLayout(
         viewSize: size,
         barEdge: edge,
         hingeStatus: hinge,
         occlusions: occlusions,
         divisions: divisions,
       );

  final FoldLayout layout;
  final EdgeInsets padding;

  Size get size => layout.viewSize;

  /// Closed, on the cover display.
  static final duoCover = FoldPose._duo(
    _cover,
    _rightBars,
    FoldBarEdge.right,
    FoldHingeStatus.closed,
    occlusions: const [
      Rect.fromLTWH(382, 0, 84, 170),
      Rect.fromLTWH(1199 / 3, 88 / 3, 37, 37),
    ],
  );

  /// Closed and turned, with the camera at the top left.
  static final duoCoverLandscapeLeft = FoldPose._duo(
    _cover.flipped,
    _leftBars,
    FoldBarEdge.left,
    FoldHingeStatus.closed,
    occlusions: const [
      Rect.fromLTWH(0, 0, 84, 82),
      Rect.fromLTWH(88 / 3, 88 / 3, 37, 37),
    ],
  );

  /// Closed and turned, with the camera at the bottom right.
  static final duoCoverLandscapeRight = FoldPose._duo(
    _cover.flipped,
    _rightBars,
    FoldBarEdge.right,
    FoldHingeStatus.closed,
    occlusions: const [
      Rect.fromLTWH(594, 384, 84, 82),
      Rect.fromLTWH(1835 / 3, 1199 / 3, 37, 37),
    ],
  );

  /// Open flat in landscape.
  static final duoOpen = FoldPose._duo(
    _inner,
    _rightBars,
    FoldBarEdge.right,
    FoldHingeStatus.fullyOpen,
    occlusions: const [_sideStatus],
  );

  /// Open flat in portrait.
  static final duoOpenPortrait = FoldPose._duo(
    _inner.flipped,
    _topBars,
    FoldBarEdge.bottom,
    FoldHingeStatus.fullyOpen,
    occlusions: const [_topStatus],
  );

  /// The left app in Split View, which has a bar edge but no room set aside.
  static final duoSplitViewLeft = FoldPose._duo(
    const Size(469, 669),
    const EdgeInsets.only(bottom: 34),
    FoldBarEdge.left,
    FoldHingeStatus.fullyOpen,
  );

  /// Half open in landscape, the fold upright.
  static final duoBook = FoldPose._duo(
    _inner,
    _rightBars,
    FoldBarEdge.right,
    FoldHingeStatus.partiallyOpen,
    occlusions: const [_sideStatus],
    divisions: const [Rect.fromLTWH(455.5, 0, 40, 669)],
  );

  /// Half open in portrait, the fold level.
  static final duoTabletop = FoldPose._duo(
    _inner.flipped,
    _topBars,
    FoldBarEdge.bottom,
    FoldHingeStatus.partiallyOpen,
    occlusions: const [_topStatus],
    divisions: const [Rect.fromLTWH(0, 455.5, 669, 40)],
  );

  static final duo = [
    duoCover,
    duoCoverLandscapeLeft,
    duoCoverLandscapeRight,
    duoOpen,
    duoOpenPortrait,
    duoSplitViewLeft,
    duoBook,
    duoTabletop,
  ];

  /// Gives [child] this pose's padding and layout, and [hingeAngle] to its
  /// effects. The test view must already have [size].
  Widget wrap(Widget child, {ValueListenable<double?>? hingeAngle}) => Builder(
    builder: (context) {
      final media = MediaQuery.of(context);
      assert(
        media.size == size,
        'Set the test view to $size before pumping this pose.',
      );
      // As on a phone, a keyboard covers the safe area below it.
      final uncovered = (padding - media.viewInsets).clamp(
        EdgeInsets.zero,
        padding,
      );
      return MediaQuery(
        data: media.copyWith(
          padding: uncovered as EdgeInsets,
          viewPadding: padding,
        ),
        child: FoldLayoutScope(
          source: AlwaysStoppedAnimation(layout),
          hingeAngle: hingeAngle,
          child: child,
        ),
      );
    },
  );
}
