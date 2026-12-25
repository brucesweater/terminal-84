#!/bin/zsh
# Builds Terminal 84, installs it on the iPhone 17 simulator and launches it silently.
# Extra arguments are passed to the app, e.g.  Tools/run.sh -autotype "hello|你好|"
set -e
cd "$(dirname "$0")/.."
SIM=35CBE3B3-9317-4A10-BB62-21C292622EA2
xcodebuild -project Terminal84.xcodeproj -scheme Terminal84 -configuration Debug \
  -destination "id=$SIM" -derivedDataPath build/DerivedData build 2>&1 \
  | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)" | head -40
APP=build/DerivedData/Build/Products/Debug-iphonesimulator/Terminal84.app
xcrun simctl install $SIM $APP
xcrun simctl terminate $SIM com.brucegao.terminal84 2>/dev/null || true
xcrun simctl launch $SIM com.brucegao.terminal84 -sound NO "$@"
