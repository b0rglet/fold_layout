# Fold Layout

Lays out Flutter UI around folds and cameras.

## Platforms

- **iOS:** the plugin reads UIKit's fold and camera regions, preferred bar edge and hinge status. This needs iOS 27.1 or later at run time and a build with the iOS 27.1 SDK or later; otherwise the snapshot has no regions. The plugin supports Swift Package Manager and CocoaPods.
- **Other platforms:** no native code. `forViewport` merges the display features Flutter reports in `MediaQuery`. `barEdge` stays `bottom` and `hingeStatus` stays `unknown`.

## Usage

```dart
Widget shell(Widget body, Widget Function(Axis) bar) => FoldLayoutScope(
  child: SafeArea(
    child: FoldBarLayout(body: body, barBuilder: (context, axis) => bar(axis)),
  ),
);

List<Rect> panes(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return FoldLayoutScope.of(context)
      .forViewport(size, MediaQuery.displayFeaturesOf(context))
      .panesIn(Offset.zero & size);
}
```

`FoldSafeAlign` and `FoldSafeCenter` place a dialog or sheet in one pane, clear of cameras and the keyboard. They call `forViewport` themselves.

## Tests

```sh
flutter test
tool/test_probe.sh
tool/test_ios.sh DEVICE_ID
```

`tool/test_probe.sh` needs a Mac with the macOS 27.1 SDK or later. `tool/test_ios.sh` passes extra arguments to `flutter test`. The device test reads three `--dart-define` values: `FOLD_TEST_ROTATION=true`, `FOLD_EXPECT_REGIONS=true|false` and `FOLD_EXPECT_POSTURE=vertical|horizontal|flat`.
