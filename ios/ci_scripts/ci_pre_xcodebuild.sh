#!/bin/sh

# Xcode Cloud: CocoaPods und Unit-Tests vor xcodebuild.
# Getrennt von ci_post_clone, damit pod install ein eigenes Timeout-Budget hat.

set -e

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
. "$SCRIPT_DIR/flutter_env.sh"

setup_flutter
ensure_cocoapods

echo "--- Running Unit Tests ---"
# Die Kalender-Tests rechnen mit deutscher Schulzeit (inkl. Sommerzeit);
# Xcode-Cloud-Maschinen laufen in einer anderen Zeitzone.
export TZ=Europe/Berlin
run_flutter test

echo "--- Preparing iOS build ---"
cd ios
pod install --deployment

echo "--- ci_pre_xcodebuild complete ---"
