import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fold_layout/fold_layout.dart';
import 'package:fold_layout/testing.dart';

void main() {
  late MediaQueryData media;
  late FoldLayout layout;
  late double? angle;
  final reader = Builder(
    builder: (context) {
      media = MediaQuery.of(context);
      layout = FoldLayoutScope.of(context);
      angle = FoldLayoutScope.hingeAngleOf(context).value;
      return const SizedBox();
    },
  );

  void setView(WidgetTester tester, FoldPose pose) {
    tester.view
      ..physicalSize = pose.size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  test('iPhone Duo poses split only while half open', () {
    List<Rect> panes(FoldPose pose) =>
        pose.layout.panesIn(Offset.zero & pose.size);
    for (final pose in FoldPose.duo) {
      if (pose == FoldPose.duoBook || pose == FoldPose.duoTabletop) continue;
      expect(panes(pose), [Offset.zero & pose.size]);
    }
    expect(panes(FoldPose.duoBook), const [
      Rect.fromLTRB(0, 0, 455.5, 669),
      Rect.fromLTRB(495.5, 0, 951, 669),
    ]);
    expect(panes(FoldPose.duoTabletop), const [
      Rect.fromLTRB(0, 0, 669, 455.5),
      Rect.fromLTRB(0, 495.5, 669, 951),
    ]);
  });

  test('the safe area of each iPhone Duo pose clears its camera regions', () {
    for (final pose in FoldPose.duo) {
      final safe = pose.padding.deflateRect(Offset.zero & pose.size);
      final regions = pose.layout.occlusions;
      expect(regions.isEmpty, pose == FoldPose.duoSplitViewLeft);
      for (final region in regions) {
        expect(safe.overlaps(region), isFalse);
      }
    }
  });

  testWidgets('a pose gives the tree its padding, layout and regions', (
    tester,
  ) async {
    for (final pose in FoldPose.duo) {
      setView(tester, pose);
      await tester.pumpWidget(pose.wrap(reader));
      expect(layout, pose.layout);
      expect(media.padding, pose.padding);
      expect(media.viewPadding, pose.padding);
      expect(media.displayFeatures, pose.layout.displayFeatures);
    }
  });

  testWidgets('a pose reaches an app that has its own scope', (tester) async {
    final app = FoldLayoutScope(child: reader);
    for (final (pose, degrees) in [
      (FoldPose.duoCover, null),
      (FoldPose.duoBook, 90.0),
    ]) {
      setView(tester, pose);
      await tester.pumpWidget(
        pose.wrap(app, hingeAngle: AlwaysStoppedAnimation(degrees)),
      );
      expect(layout, pose.layout);
      expect(angle, degrees);
    }
  });

  testWidgets('a keyboard covers the safe area below it', (tester) async {
    final pose = FoldPose.duoCover;
    setView(tester, pose);
    for (final (keyboard, bottom) in [(20.0, 14.0), (300.0, 0.0)]) {
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 3);
      await tester.pumpWidget(pose.wrap(reader));
      expect(media.padding, EdgeInsets.only(right: 84, bottom: bottom));
      expect(media.viewPadding, pose.padding);
    }
  });

  testWidgets('a pose rejects a test view of another size', (tester) async {
    await tester.pumpWidget(FoldPose.duoBook.wrap(const SizedBox()));
    expect(tester.takeException(), isAssertionError);
  });
}
