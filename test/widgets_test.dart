import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fold_layout/fold_layout.dart';

const size = Size(800, 600);
const bodyKey = Key('body');
const barKey = Key('bar');

FoldLayout layout(FoldBarEdge edge) =>
    FoldLayout(viewSize: size, barEdge: edge);

void main() {
  testWidgets('centered panels move only as far as an obstruction requires', (
    tester,
  ) async {
    final source = ValueNotifier(FoldLayout.empty);
    addTearDown(source.dispose);
    var taps = 0;
    Future<Rect> show({
      Size panel = const Size(420, 300),
      EdgeInsets padding = EdgeInsets.zero,
      double keyboard = 0,
      List<Rect> cameras = const [],
      List<Rect> divisions = const [],
      Size snapshotSize = size,
    }) async {
      source.value = FoldLayout(
        viewSize: snapshotSize,
        occlusions: cameras,
        divisions: divisions,
      );
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            viewPadding: padding,
            viewInsets: EdgeInsets.only(bottom: keyboard),
          ),
          child: FoldLayoutScope(
            source: source,
            child: FoldSafeAlign(
              child: Builder(
                builder: (context) {
                  expect(MediaQuery.viewInsetsOf(context), EdgeInsets.zero);
                  expect(MediaQuery.viewPaddingOf(context), EdgeInsets.zero);
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps++,
                    child: SizedBox.fromSize(key: bodyKey, size: panel),
                  );
                },
              ),
            ),
          ),
        ),
      );
      return tester.getRect(find.byKey(bodyKey));
    }

    for (final padding in const [
      EdgeInsets.fromLTRB(0, 0, 84, 34),
      EdgeInsets.fromLTRB(84, 34, 0, 0),
    ]) {
      expect((await show(padding: padding)).center, size.center(Offset.zero));
    }
    // The wide panel fits below the corner camera, not in the largest clear rectangle.
    expect(
      (await show(
        panel: const Size(720, 300),
        cameras: const [Rect.fromLTWH(710, 0, 90, 110)],
      )).center,
      size.center(Offset.zero),
    );
    const middleCamera = Rect.fromLTWH(360, 280, 80, 40);
    final shifted = await show(
      panel: const Size(200, 100),
      cameras: [middleCamera],
    );
    expect(shifted.center, const Offset(400, 230));
    expect(shifted.overlaps(middleCamera), isFalse);
    await tester.tapAt(shifted.center);
    await tester.pump();
    expect(taps, 1);
    final wide = await show(
      panel: const Size(750, 300),
      padding: const EdgeInsets.only(right: 70),
    );
    expect(wide, const Rect.fromLTWH(0, 150, 730, 300));
    final aboveKeyboard = await show(
      keyboard: 240,
      padding: const EdgeInsets.fromLTRB(0, 54, 70, 34),
    );
    expect(aboveKeyboard, const Rect.fromLTWH(190, 54, 420, 300));
    expect(
      (await show(panel: const Size(100, 100), keyboard: 240)).center,
      const Offset(400, 180),
    );
    const fold = Rect.fromLTRB(390, 0, 410, 600);
    final folded = await show(divisions: [fold]);
    expect(folded, const Rect.fromLTWH(0, 150, 390, 300));
    const horizontalFold = Rect.fromLTRB(0, 290, 800, 290);
    expect(
      (await show(divisions: [horizontalFold])).center,
      const Offset(400, 445),
    );
    expect(
      (await show(divisions: [fold], snapshotSize: size.flipped)).center,
      size.center(Offset.zero),
    );
    final tall = await show(
      panel: const Size(800, 600),
      cameras: [middleCamera],
    );
    expect(tall.size, const Size(800, 280));
    expect(tall.overlaps(middleCamera), isFalse);
  });

  for (final direction in TextDirection.values) {
    testWidgets(
      'physical bar placement, hit targets and state survive rotation in $direction',
      (tester) async {
        final source = ValueNotifier(FoldLayout.empty);
        addTearDown(source.dispose);
        final axes = <Axis>[];
        await tester.pumpWidget(
          Directionality(
            textDirection: direction,
            child: FoldLayoutScope(
              source: source,
              child: FoldBarLayout(
                body: const _Counter(key: bodyKey),
                barBuilder: (_, axis) {
                  axes.add(axis);
                  return SizedBox(
                    key: barKey,
                    height: axis == Axis.horizontal ? 50 : null,
                    width: axis == Axis.vertical ? 50 : null,
                    child: const _Counter(),
                  );
                },
              ),
            ),
          ),
        );
        for (final (edge, bar, body, axis) in [
          (
            FoldBarEdge.bottom,
            const Rect.fromLTRB(0, 550, 800, 600),
            const Rect.fromLTRB(0, 0, 800, 550),
            Axis.horizontal,
          ),
          (
            FoldBarEdge.right,
            const Rect.fromLTRB(750, 0, 800, 600),
            const Rect.fromLTRB(0, 0, 750, 600),
            Axis.vertical,
          ),
          (
            FoldBarEdge.left,
            const Rect.fromLTRB(0, 0, 50, 600),
            const Rect.fromLTRB(50, 0, 800, 600),
            Axis.vertical,
          ),
          (
            FoldBarEdge.bottom,
            const Rect.fromLTRB(0, 550, 800, 600),
            const Rect.fromLTRB(0, 0, 800, 550),
            Axis.horizontal,
          ),
        ]) {
          source.value = layout(edge);
          await tester.pump();
          expect(axes.last, axis);
          expect(tester.getRect(find.byKey(barKey)), bar);
          expect(tester.getRect(find.byKey(bodyKey)), body);
          await tester.tapAt(body.center);
          await tester.tapAt(bar.center);
          await tester.pump();
        }
        expect(find.text('4'), findsNWidgets(2));
      },
    );
  }

  testWidgets('each part gets the insets it touches', (tester) async {
    const media = MediaQueryData(
      size: size,
      padding: EdgeInsets.fromLTRB(20, 10, 30, 0),
      viewPadding: EdgeInsets.fromLTRB(20, 10, 30, 34),
      viewInsets: EdgeInsets.only(bottom: 200),
      textScaler: TextScaler.linear(2),
    );
    late MediaQueryData body, bar;
    await tester.pumpWidget(
      MediaQuery(
        data: media,
        child: FoldLayoutScope(
          child: FoldBarLayout(
            body: Builder(
              builder: (context) {
                body = MediaQuery.of(context);
                return const SizedBox(key: bodyKey);
              },
            ),
            barBuilder: (context, _) {
              bar = MediaQuery.of(context);
              return const SizedBox(key: barKey);
            },
          ),
        ),
      ),
    );
    expect(
      tester.getRect(find.byKey(bodyKey)),
      const Rect.fromLTRB(0, 0, 800, 516),
    );
    expect(
      tester.getRect(find.byKey(barKey)),
      const Rect.fromLTRB(0, 516, 800, 600),
    );
    expect(body.padding, const EdgeInsets.fromLTRB(20, 10, 30, 0));
    expect(body.viewInsets.bottom, 116);
    expect(bar.viewPadding, const EdgeInsets.fromLTRB(20, 0, 30, 34));
    expect(bar.viewInsets.bottom, 200);
    expect(bar.textScaler.scale(12), 24);
  });

  testWidgets(
    'one iOS subscription is shared, replayed, deduplicated and released',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      late MockStreamHandlerEventSink sink;
      var listens = 0;
      var cancels = 0;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockStreamHandler(
        const EventChannel('fold_layout/layout'),
        MockStreamHandler.inline(
          onListen: (_, events) {
            listens++;
            sink = events;
          },
          onCancel: (_) {
            cancels++;
          },
        ),
      );
      final seen = <FoldLayout>[];
      Widget scope(int id) => FoldLayoutScope(
        key: ValueKey(id),
        child: Builder(
          builder: (context) {
            seen.add(FoldLayoutScope.of(context));
            return const SizedBox();
          },
        ),
      );
      final first = scope(1);
      final second = scope(2);
      const event = {
        'width': 800.0,
        'height': 600,
        'barEdge': 'right',
        'occlusions': [
          [780, -20, 40, 60],
        ],
        'divisions': [
          [390, 0, 20, 600],
        ],
      };
      try {
        await tester.pumpWidget(
          Stack(textDirection: TextDirection.ltr, children: [first]),
        );
        expect(listens, 1);
        sink.success(event);
        await tester.pumpAndSettle();
        expect(seen.last.barEdge, FoldBarEdge.right);
        expect(seen.last.occlusions, [const Rect.fromLTWH(780, 0, 20, 40)]);
        expect(seen.last.divisions, [const Rect.fromLTWH(390, 0, 20, 600)]);
        final builds = seen.length;
        sink.success(event);
        await tester.pumpAndSettle();
        expect(seen.length, builds);
        expect(seen.last.hingeStatus, FoldHingeStatus.unknown);
        sink.success({...event, 'hingeStatus': 'closed'});
        await tester.pumpAndSettle();
        expect(seen.last.hingeStatus, FoldHingeStatus.closed);
        await tester.pumpWidget(
          Stack(textDirection: TextDirection.ltr, children: [first, second]),
        );
        expect(listens, 1);
        expect(seen.last.barEdge, FoldBarEdge.right);
        await tester.pumpWidget(
          Stack(textDirection: TextDirection.ltr, children: [second]),
        );
        expect(cancels, 0);
        sink.success({
          ...event,
          'divisions': [],
          'occlusions': [],
          'barEdge': 'bottom',
        });
        await tester.pumpAndSettle();
        expect(seen.last.divisions, isEmpty);
        expect(seen.last.occlusions, isEmpty);
        expect(seen.last.barEdge, FoldBarEdge.bottom);
        sink.error(code: 'view_detached');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isA<PlatformException>());
        expect(seen.last, FoldLayout(viewSize: size));
        sink.success(event);
        await tester.pumpAndSettle();
        expect(seen.last.barEdge, FoldBarEdge.right);
        await tester.pumpWidget(const SizedBox());
        expect(cancels, 1);
        await tester.pumpWidget(first);
        expect(listens, 2);
        expect(seen.last, FoldLayout(viewSize: size));
      } finally {
        await tester.pumpWidget(const SizedBox());
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets('without a scope, a panel avoids a fold reported by Flutter', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(
          size: size,
          displayFeatures: [
            DisplayFeature(
              bounds: Rect.fromLTWH(400, 0, 0, 600),
              type: DisplayFeatureType.fold,
              state: DisplayFeatureState.postureHalfOpened,
            ),
          ],
        ),
        child: FoldSafeAlign(
          child: SizedBox(key: bodyKey, width: 300, height: 200),
        ),
      ),
    );
    expect(
      tester.getRect(find.byKey(bodyKey)),
      const Rect.fromLTWH(50, 200, 300, 200),
    );
  });

  testWidgets('a scope publishes its regions where Flutter reports none', (
    tester,
  ) async {
    final source = ValueNotifier(FoldLayout.empty);
    addTearDown(source.dispose);
    late List<DisplayFeature> features;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FoldLayoutScope(
          source: source,
          child: Builder(
            builder: (context) {
              features = MediaQuery.displayFeaturesOf(context);
              return const _Counter();
            },
          ),
        ),
      ),
    );
    expect(features, isEmpty);
    await tester.tap(find.text('0'));
    source.value = FoldLayout(
      viewSize: size,
      occlusions: const [Rect.fromLTWH(760, 0, 40, 40)],
      divisions: const [Rect.fromLTWH(390, 0, 20, 600)],
    );
    await tester.pump();
    expect(features, const [
      DisplayFeature(
        bounds: Rect.fromLTWH(760, 0, 40, 40),
        type: DisplayFeatureType.cutout,
        state: DisplayFeatureState.unknown,
      ),
      DisplayFeature(
        bounds: Rect.fromLTWH(390, 0, 20, 600),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureHalfOpened,
      ),
    ]);
    expect(find.text('1'), findsOneWidget);
    source.value = FoldLayout(
      viewSize: size.flipped,
      divisions: const [Rect.fromLTWH(290, 0, 20, 800)],
    );
    await tester.pump();
    expect(features, isEmpty);
  });

  testWidgets('published regions rebuild dependents only when they change', (
    tester,
  ) async {
    final source = ValueNotifier(
      FoldLayout(
        viewSize: size,
        divisions: const [Rect.fromLTWH(390, 0, 20, 600)],
      ),
    );
    addTearDown(source.dispose);
    var builds = 0;
    final reader = Builder(
      builder: (context) {
        MediaQuery.displayFeaturesOf(context);
        builds++;
        return const SizedBox();
      },
    );
    for (final keyboard in [0.0, 200.0]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            viewInsets: EdgeInsets.only(bottom: keyboard),
          ),
          child: FoldLayoutScope(source: source, child: reader),
        ),
      );
    }
    expect(builds, 1);
  });

  testWidgets('a scope leaves the display features Flutter reports alone', (
    tester,
  ) async {
    const reported = [
      DisplayFeature(
        bounds: Rect.fromLTWH(400, 0, 0, 600),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureHalfOpened,
      ),
    ];
    final source = ValueNotifier(
      FoldLayout(
        viewSize: size,
        occlusions: const [Rect.fromLTWH(760, 0, 40, 40)],
      ),
    );
    addTearDown(source.dispose);
    late List<DisplayFeature> features;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: size, displayFeatures: reported),
        child: FoldLayoutScope(
          source: source,
          child: Builder(
            builder: (context) {
              features = MediaQuery.displayFeaturesOf(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(features, reported);
  });

  testWidgets("Flutter's own dialog keeps to one side of a published fold", (
    tester,
  ) async {
    final source = ValueNotifier(
      FoldLayout(
        viewSize: size,
        divisions: const [Rect.fromLTWH(390, 0, 20, 600)],
      ),
    );
    addTearDown(source.dispose);
    late BuildContext page;
    await tester.pumpWidget(
      FoldLayoutScope(
        source: source,
        child: WidgetsApp(
          color: const Color(0xFF000000),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: Builder(
            builder: (context) {
              page = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    showGeneralDialog<void>(
      context: page,
      pageBuilder: (_, _, _) =>
          const Center(child: SizedBox(key: bodyKey, width: 300, height: 200)),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(bodyKey)),
      const Rect.fromLTWH(45, 200, 300, 200),
    );
  });

  testWidgets(
    'a non-iOS scope and an absent scope both allow ordinary phone layout',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        final reader = Builder(
          builder: (context) {
            expect(FoldLayoutScope.of(context), FoldLayout(viewSize: size));
            return const SizedBox();
          },
        );
        await tester.pumpWidget(reader);
        await tester.pumpWidget(FoldLayoutScope(child: reader));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}

class _Counter extends StatefulWidget {
  const _Counter({super.key});
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var taps = 0;
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => taps++),
    child: Center(child: Text('$taps')),
  );
}
