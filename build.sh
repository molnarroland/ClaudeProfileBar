#!/bin/sh
# Release build from the command line; puts ClaudeProfileBar.app next to this script.
set -e
cd "$(dirname "$0")"
xcodebuild -project ClaudeProfileBar.xcodeproj -scheme ClaudeProfileBar -configuration Release \
  -destination "generic/platform=macOS" -derivedDataPath .build -allowProvisioningUpdates -quiet build
rm -rf ClaudeProfileBar.app
cp -R .build/Build/Products/Release/ClaudeProfileBar.app .
echo "Built $PWD/ClaudeProfileBar.app — move it to /Applications, then open it."
