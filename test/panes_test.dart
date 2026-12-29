import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fold_layout/fold_layout.dart';
import 'package:fold_layout/testing.dart';

const bodyKey = Key('body'), barKey = Key('bar'), panelKey = Key('panel');

void main() {
  Future<void> show(WidgetTester tester, FoldPose pose, Widget child) async {
    tester.view
      ..physicalSize = pose.size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      pose.wrap(Directionality(textDirection: TextDirection.ltr, child: child)),
    );
  }

  for (final (name, pose, bar, body) in [
    (
      'closed',
      FoldPose.duoCover,
      const Rect.fromLTRB(382, 170, 466, 644),
      const Rect.fromLTRB(0, 0, 382, 678),
    ),
    (
      'closed, camera at the top left',
      FoldPose.duoCoverLandscapeLeft,
      const Rect.fromLTRB(0, 82, 84, 432),
      const Rect.fromLTRB(84, 0, 678, 466),
    ),
    (
      'closed, camera at the bottom right',
      FoldPose.duoCoverLandscapeRight,
      const Rect.fromLTRB(594, 0, 678, 384),
      const Rect.fromLTRB(0, 0, 594, 466),
    ),
    (
      'open',
      FoldPose.duoOpen,
      const Rect.fromLTRB(867, 120, 951, 635),
      const Rect.fromLTRB(0, 0, 867, 669),
    ),
    (
      'open in portrait',
      FoldPose.duoOpenPortrait,
      const Rect.fromLTRB(0, 867, 669, 951),
      const Rect.fromLTRB(0, 0, 669, 867),
    ),
    (
      'Split View, left',
      FoldPose.duoSplitViewLeft,
      const Rect.fromLTRB(0, 0, 50, 635),
      const Rect.fromLTRB(50, 0, 469, 669),
    ),
  ]) {
    testWidgets('$name: the bar takes the edge the system prefers', (
      tester,
    ) async {
      await show(
        tester,
        pose,
        FoldBarLayout(
          body: const SizedBox(key: bodyKey),
          barBuilder: (_, _) => const SizedBox(key: barKey),
        ),
      );
      expect(tester.getRect(find.byKey(barKey)), bar);
      expect(tester.getRect(find.byKey(bodyKey)), body);
    });
  }

  testWidgets('two panes keep their state as the phone folds and opens', (
    tester,
  ) async {
    final panes = FoldPanes(
      first: const _Counter('a'),
      second: const _Counter('b'),
      flat: (_, first, second) => Row(
        children: [
          SizedBox(width: 300, child: first),
          Expanded(child: second),
        ],
      ),
    );
    await show(tester, FoldPose.duoOpen, panes);
    await tester.tap(find.text('a0'));
    await tester.tap(find.text('b0'));
    await show(tester, FoldPose.duoBook, panes);
    expect(tester.getRect(find.byType(_Counter).first).right, 455.5);
    expect(tester.getRect(find.byType(_Counter).last).left, 495.5);
    await show(tester, FoldPose.duoOpen, panes);
    expect(tester.getRect(find.byType(_Counter).first).right, 300);
    expect(find.text('a1'), findsOneWidget);
    expect(find.text('b1'), findsOneWidget);
  });

  for (final direction in TextDirection.values) {
    testWidgets('a bar and two panes share a half-open phone in $direction', (
      tester,
    ) async {
      await show(
        tester,
        FoldPose.duoBook,
        Directionality(
          textDirection: direction,
          child: FoldBarLayout(
            barBuilder: (_, _) => const SizedBox(key: barKey),
            body: FoldPanes(
              first: const SizedBox(key: bodyKey),
              second: const SizedBox(key: panelKey),
              flat: (_, first, second) => first,
            ),
          ),
        ),
      );
      const left = Rect.fromLTRB(0, 0, 455.5, 669);
      const right = Rect.fromLTRB(495.5, 0, 867, 669);
      final ltr = direction == TextDirection.ltr;
      expect(tester.getRect(find.byKey(bodyKey)), ltr ? left : right);
      expect(tester.getRect(find.byKey(panelKey)), ltr ? right : left);
      expect(
        tester.getRect(find.byKey(barKey)),
        const Rect.fromLTRB(867, 120, 951, 635),
      );
    });
  }

  testWidgets('the keyboard stays in the lower half of a tabletop pose', (
    tester,
  ) async {
    final insets = <double>[];
    final reader = Builder(
      builder: (context) {
        insets.add(MediaQuery.viewInsetsOf(context).bottom);
        return const SizedBox();
      },
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 340);
    await show(
      tester,
      FoldPose.duoTabletop,
      FoldPanes(
        first: reader,
        second: reader,
        flat: (_, first, second) => first,
      ),
    );
    expect(insets, [0, 340]);
  });

  testWidgets('a route of a navigator in a pane fits that pane', (
    tester,
  ) async {
    late BuildContext page;
    late MediaQueryData media;
    await show(
      tester,
      FoldPose.duoBook,
      FoldPanes(
        first: const SizedBox(),
        second: Navigator(
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (context, _, _) {
              page = context;
              media = MediaQuery.of(context);
              return const SizedBox();
            },
          ),
        ),
        flat: (_, first, second) => second,
      ),
    );
    expect(media.size, const Size(455.5, 669));
    expect(media.padding, const EdgeInsets.only(right: 84, bottom: 34));
    showGeneralDialog<void>(
      context: page,
      useRootNavigator: false,
      pageBuilder: (_, _, _) => const FoldSafeAlign(
        alignment: Alignment.topRight,
        child: SizedBox(key: panelKey, width: 300, height: 200),
      ),
    );
    await tester.pumpAndSettle();
    // Beside the strip with the status area, inside the right pane.
    expect(
      tester.getRect(find.byKey(panelKey)),
      const Rect.fromLTWH(567, 0, 300, 200),
    );
  });

  testWidgets('an anchor opens a dialog in the pane that asked for it', (
    tester,
  ) async {
    await show(
      tester,
      FoldPose.duoBook,
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: FoldPanes(
          first: const SizedBox(),
          second: const SizedBox(key: bodyKey),
          flat: (_, first, second) => second,
        ),
      ),
    );
    final caller = tester.element(find.byKey(bodyKey));
    showGeneralDialog<void>(
      context: caller,
      anchorPoint: FoldLayoutScope.anchorOf(caller),
      pageBuilder: (_, _, _) =>
          const Center(child: SizedBox(key: panelKey, width: 300, height: 200)),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(panelKey)).left, greaterThan(495));
  });

  testWidgets('keyboard frames rebuild no reader of display features', (
    tester,
  ) async {
    var builds = 0;
    final reader = Builder(
      builder: (context) {
        MediaQuery.displayFeaturesOf(context);
        builds++;
        return const SizedBox();
      },
    );
    // The right pane holds the status area.
    final child = FoldPanes(
      first: reader,
      second: reader,
      flat: (_, first, second) => first,
    );
    await show(tester, FoldPose.duoBook, child);
    expect(builds, 2);
    for (var frame = 1; frame <= 30; frame++) {
      tester.view.viewInsets = FakeViewPadding(bottom: frame * 10);
      await tester.pump();
    }
    expect(builds, 2);
  });
}

class _Counter extends StatefulWidget {
  const _Counter(this.name);
  final String name;
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var taps = 0;
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => taps++),
    child: Center(child: Text('${widget.name}$taps')),
  );
}
