#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo 'Usage: test_ios.sh DEVICE_ID [flutter test options]' >&2
  exit 2
fi
device=$1
shift
package_dir=$(cd "$(dirname "$0")/.." && pwd)
flutter_bin=${FLUTTER_BIN:-"$package_dir/.fvm/flutter_sdk/bin/flutter"}
[[ -x $flutter_bin ]] || flutter_bin=flutter
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

"$flutter_bin" create --platforms=ios --no-pub --org dev.foldlayout.test \
  --project-name fold_layout_host "$scratch/host"
ln -s "$package_dir" "$scratch/fold_layout"
cd "$scratch/host"
cat > pubspec.yaml <<'YAML'
name: fold_layout_host
version: 0.1.0+1
publish_to: none
environment:
  sdk: ^3.14.0
dependencies:
  flutter:
    sdk: flutter
  fold_layout:
    path: ../fold_layout
dev_dependencies:
  flutter_test:
    sdk: flutter
  integration_test:
    sdk: flutter
YAML
mkdir -p integration_test
cp "$package_dir/integration_test/layout_test.dart" integration_test/
"$flutter_bin" pub get
"$flutter_bin" test --no-pub -d "$device" "$@" integration_test/layout_test.dart
