# Fold Layout

Lays out Flutter UI around folds and cameras, and animates it with the hinge. Made for iPhone Duo; the layout also works on Android foldables.

## Features

| Feature | iPhone Duo | Android foldables |
| --- | --- | --- |
| **Two panes** on either side of a half-open fold, which keep their state: `FoldPanes` | Yes | Yes |
| **Dialogs and sheets** in one pane, clear of cameras and the keyboard: `FoldSafeAlign` | Yes | Yes |
| **Fold and camera positions**, and whether the phone is half open: `FoldLayoutScope.of` | Yes | Yes |
| **A bar** on the edge the system prefers: `FoldBarLayout` | Side or bottom | Bottom |
| **Fade and blur** as the phone shuts: `FoldTransition` | Yes | No |
| **Your own animations** that follow the hinge: `FoldLayoutScope.flatnessOf` | Yes | No |

On other devices the same code gives an ordinary layout, with the bar at the bottom and no animation.

## Platforms

- **iOS:** the plugin reads UIKit's fold and camera regions, preferred bar edge, hinge status and hinge angle. This needs iOS 27.1 or later at run time and a build with the iOS 27.1 SDK or later; otherwise there are no regions and no angle. The plugin supports Swift Package Manager and CocoaPods.
- **Other platforms:** no native code. The regions are the display features Flutter reports in `MediaQuery`, and `hingeStatus` follows the posture of the fold among them, so it never reads `closed`.

## Setup

```yaml
dependencies:
  fold_layout:
    git: https://github.com/b0rglet/fold_layout.git
```

Put one scope above the navigator, in the `builder` of your app widget:

```dart
builder: (context, child) => FoldLayoutScope(child: child!),
```

Where Flutter reports no display features, the scope publishes its regions in `MediaQuery`. Flutter's own dialogs and sheets then keep to one side of a fold.

## Usage

```dart
FoldBarLayout(
  barBuilder: (context, axis) => MyBar(axis),
  body: FoldTransition(
    child: FoldPanes(
      first: const Rooms(),
      second: const Chat(),
      flat: (context, first, second) => MediaQuery.sizeOf(context).width < 700
          ? first
          : Row(
              children: [
                SizedBox(width: 320, child: first),
                Expanded(child: second),
              ],
            ),
    ),
  ),
)
```

- At the side of an iPhone Duo, the bar fills the strip below the status area.
- A navigator inside a pane keeps its routes there.
- `FoldLayoutScope.anchorOf(context)`, passed as the `anchorPoint` of a dialog, opens it in the pane of the widget at `context`.
- For a layout of your own, `FoldLayoutScope.of(context)` has `panesIn`, `clearRectsIn` and `navigationBarIn`.

## Fold animations

`FoldLayoutScope.flatnessOf(context)` is an `Animation<double>`: 1 while the window is flat, 0.5 at a right angle and 0 when shut. It drives any Flutter transition:

```dart
ScaleTransition(
  scale: FoldLayoutScope.flatnessOf(context).drive(Tween(begin: 0.8, end: 1)),
  child: const Chat(),
)
```

iOS decides how often and how precisely it reports the angle, so a spring fills in the movement. The animation moves as soon as the hinge does, while the layout waits until iOS marks the fold active. Where no fold crosses the window, as on the outer screen and on other devices, the animation stays at 1. `FoldLayoutScope.hingeAngleOf(context)` gives the reported angle in degrees, or null there.

To try an animation on a device without a fold, pass the scope a `hingeAngle` of your own, for example from a slider.

## Limits

- Panes split at a fold only while it is partly open. A hinge that has width splits them when flat too.
- `FoldBarLayout`, `FoldPanes` and `FoldSafeAlign` must fill the view or a `FoldPane`.

## Test poses

```dart
import 'package:fold_layout/testing.dart';

testWidgets('splits at the fold', (tester) async {
  final pose = FoldPose.duoBook;
  tester.view
    ..physicalSize = pose.size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(pose.wrap(const MyApp()));
});
```

`FoldPose.duo` lists the iPhone Duo poses: `duoCover`, `duoCoverLandscapeLeft`, `duoCoverLandscapeRight`, `duoOpen`, `duoOpenPortrait`, `duoSplitViewLeft`, `duoBook` and `duoTabletop`. `wrap` supplies the pose's safe area and layout, and takes a `hingeAngle` for animations.

## Tests

```sh
flutter test
tool/test_probe.sh
tool/test_ios.sh DEVICE_ID
```

`tool/test_probe.sh` needs a Mac with the macOS 27.1 SDK or later. `tool/test_ios.sh` passes extra arguments to `flutter test`. The device test reads three `--dart-define` values: `FOLD_TEST_ROTATION=true`, `FOLD_EXPECT_HINGE=true|false` and `FOLD_EXPECT_POSTURE=vertical|horizontal|flat`.
