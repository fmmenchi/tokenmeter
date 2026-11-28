#!/bin/sh
# Builds the checked-out branch and opens it without installing it, so a change can be tried before it is merged.
# It quits the running TokenMeter first, installed or not: two gauge icons in the menu bar would be confusing. The copy in
# /Applications is not touched; open it again to go back.
#
# The build is copied to ~/Applications and opened from there, so its widget shows in Edit Widgets: chronod ignores an
# extension whose app sits in a hidden folder such as .build, and two registered copies of the same extension hide both.
set -eu
cd "$(dirname "$0")/.."

LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
BUILT=.build/xcode/Build/Products/Debug/TokenMeter.app
PREVIEW="$HOME/Applications/TokenMeter.app"
INSTALLED=/Applications/TokenMeter.app

# --done ends the preview: the copy left in ~/Applications would hide the installed widget, the same extension twice.
if [ "${1:-}" = "--done" ]; then
  pkill -x TokenMeter || true
  while pgrep -x TokenMeter >/dev/null; do sleep 0.2; done
  if [ -d "$PREVIEW" ]; then
    pluginkit -r "$PREVIEW/Contents/PlugIns/TokenMeterWidget.appex" 2>/dev/null || true
    "$LSREGISTER" -u "$PREVIEW" 2>/dev/null || true
    rm -rf "$PREVIEW"
  fi
  if [ -d "$INSTALLED" ]; then
    "$LSREGISTER" -f -R "$INSTALLED"
    pluginkit -a "$INSTALLED/Contents/PlugIns/TokenMeterWidget.appex" 2>/dev/null || true
    # The widget host keeps the preview's widget until it starts again; launchd restarts it.
    killall chronod 2>/dev/null || true
    open "$INSTALLED"
    echo "Preview removed; $INSTALLED is open again."
  else
    echo "Preview removed; nothing is installed in /Applications."
  fi
  exit 0
fi

xcodegen generate -q
# macOS refuses to change an app bundle that has run ("Operation not permitted"), but lets it be deleted: start clean.
rm -rf "$BUILT"
xcodebuild -project TokenMeter.xcodeproj -scheme TokenMeter -configuration Debug \
  -derivedDataPath .build/xcode -allowProvisioningUpdates -quiet build
pkill -x TokenMeter || true
# open fails with -600 if the old process is still going away.
while pgrep -x TokenMeter >/dev/null; do sleep 0.2; done

# The build product stays unregistered, so only the copy in ~/Applications offers the widget.
pluginkit -r "$BUILT/Contents/PlugIns/TokenMeterWidget.appex" 2>/dev/null || true
"$LSREGISTER" -u "$BUILT" 2>/dev/null || true

mkdir -p "$HOME/Applications"
rm -rf "$PREVIEW"
ditto "$BUILT" "$PREVIEW"
"$LSREGISTER" -f -R "$PREVIEW"
pluginkit -a "$PREVIEW/Contents/PlugIns/TokenMeterWidget.appex"
open "$PREVIEW"
echo "Opened $PREVIEW. To go back to the installed app: ./scripts/preview.sh --done"
