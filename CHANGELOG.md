## Unreleased

- Added the hinge angle on iOS: `FoldLayoutScope.flatnessOf` animates with it, `hingeAngleOf` gives it in degrees, and `FoldTransition` fades and blurs a widget as the phone shuts.
- Added `FoldPanes` and `FoldPane`, which keep content, sheets and dialogs on their side of a fold.
- Added `FoldLayoutScope.anchorOf`, `FoldLayout.inside`, `FoldBarEdge.axis` and `FoldBarEdge.beside`.
- Added `testing.dart` with `FoldPose`, the windows of an iPhone Duo in eight poses.
- Added a CocoaPods spec.
- `FoldLayoutScope` publishes its regions in `MediaQuery` where Flutter reports none.
- `hingeStatus` follows the posture Flutter reports where the platform gives none, as on Android.
- Fixed: a fold with a width divided the view while it lay flat.

Breaking:

- `FoldLayoutScope.of` includes the display features Flutter reports, so `forViewport` needs only the size.
- `FoldBarLayout` takes the whole view instead of a `SafeArea`, and places the bar in the strip of an iPhone Duo.
- Removed `FoldSafeCenter`, which is `FoldSafeAlign` with its defaults, `supportsReservedRegions` and `matchesView`.

## 0.1.0

- Initial release.
