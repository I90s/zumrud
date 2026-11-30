#!/bin/bash
# Wraps the FFmpeg and dav1d static libraries in one dynamic framework. Being a separate, replaceable file
# inside the app is what the LGPL asks for, and the App Store only takes dynamic code as frameworks.
set -euo pipefail
cd "$(dirname "$0")/.."
V=Vendor/ffmpeg
VERSION=7.1.5
WORK=build/zffmpeg
rm -rf "$WORK" Vendor/ZFFmpeg.xcframework
args=()
for SDK in iphoneos iphonesimulator; do
  [ $SDK = iphoneos ] && { TRIPLE=arm64-apple-ios17.0; PLATFORM=iPhoneOS; } || { TRIPLE=arm64-apple-ios17.0-simulator; PLATFORM=iPhoneSimulator; }
  FW="$WORK/$SDK/ZFFmpeg.framework"
  mkdir -p "$FW"
  xcrun --sdk $SDK clang -target $TRIPLE -isysroot "$(xcrun --sdk $SDK --show-sdk-path)" -dynamiclib \
    -Wl,-all_load $V/$SDK/lib/libavformat.a $V/$SDK/lib/libavcodec.a $V/$SDK/lib/libswscale.a $V/$SDK/lib/libswresample.a $V/$SDK/lib/libavutil.a $V/$SDK/lib/libdav1d.a \
    -lz -install_name @rpath/ZFFmpeg.framework/ZFFmpeg -current_version $VERSION -compatibility_version 1.0 -o "$FW/ZFFmpeg"
  strip -x "$FW/ZFFmpeg"
  cat > "$FW/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleExecutable</key><string>ZFFmpeg</string>
<key>CFBundleIdentifier</key><string>com.zumrud.ffmpeg</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleName</key><string>ZFFmpeg</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleSupportedPlatforms</key><array><string>$PLATFORM</string></array>
<key>MinimumOSVersion</key><string>17.0</string>
</dict></plist>
EOF
  cp scripts/ZFFmpeg-PrivacyInfo.xcprivacy "$FW/PrivacyInfo.xcprivacy"
  args+=(-framework "$FW")
done
xcodebuild -create-xcframework "${args[@]}" -output Vendor/ZFFmpeg.xcframework | tail -1
