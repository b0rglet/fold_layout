import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fold_layout/fold_layout.dart';
import 'package:fold_layout/testing.dart';

const frame = Duration(milliseconds: 16);
const settled = Duration(seconds: 1);

void main() {
  late ValueNotifier<FoldLayout> source;
  late ValueNotifier<double?> angle;
  late Animation<double> flatness;

  setUp(() {
    source = ValueNotifier(FoldPose.duoBook.layout);
    angle = ValueNotifier(null);
  });
  tearDown(() {
    source.dispose();
    angle.dispose();
  });

  Widget app(Widget child, {Size? size}) => Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(size: size ?? source.value.viewSize),
      child: FoldLayoutScope(source: source, hingeAngle: angle, child: child),
    ),
  );

  final reader = Builder(
    builder: (context) {
      flatness = FoldLayoutScope.flatnessOf(context);
      return const SizedBox();
    },
  );

  /// Moves the hinge, and the window with it, and draws one frame.
  Future<void> move(
    WidgetTester tester,
    FoldLayout layout,
    double? degrees, {
    Widget? child,
  }) async {
    source.value = layout;
    angle.value = degrees;
    await tester.pumpWidget(app(child ?? reader));
  }

  testWidgets('the animation glides to each angle and rests on it', (
    tester,
  ) async {
    await move(tester, FoldPose.duoOpen.layout, 180);
    expect(flatness.value, 1);

    await move(tester, FoldPose.duoBook.layout, 90);
    var last = flatness.value;
    expect(last, 1, reason: 'A step of 90 degrees starts gently');
    for (var i = 0; i < 60; i++) {
      await tester.pump(frame);
      expect(flatness.value, inInclusiveRange(last - 0.1, last));
      last = flatness.value;
    }
    expect(last, 0.5);
    expect(tester.binding.hasScheduledFrame, isFalse);

    await move(tester, FoldPose.duoOpen.layout, 180);
    await tester.pump(frame * 3);
    expect(flatness.value, inExclusiveRange(0.5, 1));
    await tester.pump(settled);
    expect(flatness.value, 1);
  });

  testWidgets('the animation keeps up with a new angle on every frame', (
    tester,
  ) async {
    await move(tester, FoldPose.duoBook.layout, 170);
    for (var degrees = 170.0; degrees >= 20; degrees -= 3) {
      angle.value = degrees;
      await tester.pump(frame);
    }
    // 3 degrees a frame shut the phone in a second. The rest is the lag.
    expect(flatness.value, closeTo(20 / 180, 0.08));
  });

  testWidgets('a quick close animates before iOS marks the fold active', (
    tester,
  ) async {
    await move(tester, FoldPose.duoOpen.layout, 180);
    final closing = FoldLayout(
      viewSize: FoldPose.duoOpen.size,
      hingeStatus: FoldHingeStatus.partiallyOpen,
    );
    await move(tester, closing, 45);
    await tester.pump(settled);
    expect(flatness.value, 0.25);
  });

  testWidgets('a window without a fold stays flat', (tester) async {
    for (final layout in [FoldPose.duoCover.layout, FoldLayout.empty]) {
      await move(tester, layout, null);
      expect(flatness.value, 1);
    }
    var ticks = 0;
    void count() => ticks++;
    flatness.addListener(count);
    await tester.pumpWidget(app(reader, size: const Size(400, 500)));
    expect(ticks, 0, reason: 'A new window size moves no hinge');
    flatness.removeListener(count);
  });

  testWidgets('a window takes up the angle at once and drops it at once', (
    tester,
  ) async {
    await move(tester, FoldPose.duoCover.layout, null);
    expect(flatness.value, 1);

    // The phone opens and shows the window on the inner screen.
    await move(tester, FoldPose.duoBook.layout, 60);
    expect(flatness.value, 60 / 180);

    // It shuts again, and the outer screen takes over while the spring runs.
    angle.value = 0;
    await tester.pump(frame);
    await tester.pump(frame);
    expect(flatness.value, inExclusiveRange(0, 60 / 180));
    await move(tester, FoldPose.duoCover.layout, null);
    expect(flatness.value, 1);
    await tester.pump(frame);
    expect(flatness.value, 1);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a phone that is open as far as it goes counts as flat', (
    tester,
  ) async {
    await move(tester, FoldPose.duoBook.layout, 170);
    await move(tester, FoldPose.duoOpen.layout, 176);
    await tester.pump(settled);
    expect(flatness.value, 1);
  });

  testWidgets('turning a half-open phone keeps the effect', (tester) async {
    await move(tester, FoldPose.duoBook.layout, 60);
    await tester.pump(settled);
    // UIKit already has the new size, Flutter still draws the old one.
    source.value = FoldPose.duoTabletop.layout;
    await tester.pumpWidget(app(reader, size: FoldPose.duoBook.size));
    expect(flatness.value, closeTo(1 / 3, 1e-3));
    await tester.pumpWidget(app(reader));
    expect(flatness.value, closeTo(1 / 3, 1e-3));
  });

  testWidgets('a moving hinge rebuilds nothing by itself', (tester) async {
    var builds = 0;
    late ValueListenable<double?> degrees;
    await move(
      tester,
      FoldPose.duoBook.layout,
      90,
      child: Builder(
        builder: (context) {
          builds++;
          FoldLayoutScope.of(context);
          degrees = FoldLayoutScope.hingeAngleOf(context);
          return const SizedBox();
        },
      ),
    );
    for (final value in [60.0, 40.0]) {
      angle.value = value;
      expect(degrees.value, value);
      expect(
        tester.binding.hasScheduledFrame,
        isFalse,
        reason: 'No effect asked for frames',
      );
    }
    await tester.pump(settled);
    expect(builds, 1);
  });

  testWidgets('a transition fades and blurs between shut and half open', (
    tester,
  ) async {
    var states = 0;
    final child = FoldTransition(
      child: StatefulBuilder(
        builder: (context, _) {
          states++;
          return const SizedBox();
        },
      ),
    );
    for (final (layout, degrees, opacity, sigma) in [
      (FoldPose.duoOpen.layout, 180.0, 1.0, 0.0),
      (FoldPose.duoBook.layout, 120.0, 1.0, 0.0),
      (FoldPose.duoBook.layout, 90.0, 1.0, 0.0),
      (FoldPose.duoBook.layout, 45.0, 0.5, 10.0),
      (FoldPose.duoBook.layout, 0.0, 0.0, 20.0),
      (FoldPose.duoCover.layout, null, 1.0, 0.0),
    ]) {
      await move(tester, layout, degrees, child: child);
      await tester.pump(settled);
      final fade = tester.widget<FadeTransition>(find.byType(FadeTransition));
      final blur = tester.widget<ImageFiltered>(find.byType(ImageFiltered));
      expect(fade.opacity.value, closeTo(opacity, 1e-6), reason: '$degrees');
      expect(blur.enabled, sigma > 0, reason: '$degrees');
      expect(
        blur.imageFilter.toString(),
        contains('blur($sigma, $sigma'),
        reason: '$degrees',
      );
    }
    expect(states, 1, reason: 'The child is neither rebuilt nor remounted');
  });

  testWidgets('a pane follows the hinge of its window', (tester) async {
    final pose = FoldPose.duoBook;
    tester.view
      ..physicalSize = pose.size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    angle.value = 45;
    await tester.pumpWidget(
      pose.wrap(
        hingeAngle: angle,
        Directionality(
          textDirection: TextDirection.ltr,
          child: FoldPanes(
            first: const SizedBox(),
            second: reader,
            flat: (context, first, second) => first,
          ),
        ),
      ),
    );
    expect(flatness.value, 0.25);
  });

  testWidgets('the platform sends angles on their own', (tester) async {
    late MockStreamHandlerEventSink sink;
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('fold_layout/layout'),
      MockStreamHandler.inline(
        onListen: (_, events) {
          sink = events;
        },
      ),
    );
    var layouts = 0;
    late ValueListenable<double?> degrees;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: FoldPose.duoBook.size),
        child: FoldLayoutScope(
          child: Builder(
            builder: (context) {
              layouts++;
              FoldLayoutScope.of(context);
              degrees = FoldLayoutScope.hingeAngleOf(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(degrees.value, isNull);
    for (final event in [112.5, 90, null]) {
      sink.success(event);
      await tester.pump();
      expect(degrees.value, event);
    }
    sink.success(45.0);
    await tester.pump();
    expect(layouts, 1);
    await tester.pumpWidget(const SizedBox());
    expect(degrees.value, isNull, reason: 'Nothing listens any more');
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('an angle alone previews an effect on any device', (
    tester,
  ) async {
    angle.value = 45;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(400, 800)),
        child: FoldLayoutScope(hingeAngle: angle, child: reader),
      ),
    );
    expect(flatness.value, 0.25);
  });

  testWidgets('without a scope the window is flat', (tester) async {
    await tester.pumpWidget(reader);
    expect(flatness.value, 1);
  });
}
