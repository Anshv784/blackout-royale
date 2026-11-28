#!/bin/zsh
# Build the Android APK (and optionally install it on a connected phone): ./build.sh [install]
#   needs: Godot 4.5+, Rust + cargo-ndk, the Android SDK/NDK, JDK 17
#   signing key: KEYSTORE (default ~/.config/blackout-royale/release.keystore), password in KEYSTORE_PASS_FILE
set -e
cd "$(dirname "$0")"
SDK=${ANDROID_SDK_ROOT:-~/.bubblewrap/android_sdk}
export ANDROID_NDK_HOME=${ANDROID_NDK_HOME:-$(ls -d $SDK/ndk/* | tail -1)}
# 1. the Rust game core + Solana client, for the phone
(cd rust && cargo ndk -t arm64-v8a -P 24 -o ../godot/bin/android build --release -p blackout-gd)
# 2. the Godot export
cd godot
pkill -f GradleDaemon 2>/dev/null || true
export JAVA_TOOL_OPTIONS="-Djava.net.preferIPv4Stack=true"
KEYSTORE=${KEYSTORE:-~/.config/blackout-royale/release.keystore}
KEYSTORE_PASS_FILE=${KEYSTORE_PASS_FILE:-~/.config/blackout-royale/android-keystore.txt}
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$KEYSTORE GODOT_ANDROID_KEYSTORE_RELEASE_USER=blackoutroyale
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(sed -n 's/^password: //p' $KEYSTORE_PASS_FILE)"
mkdir -p ../build
perl -e 'alarm 1500; exec @ARGV' godot --headless --path . --export-release "Android" ../build/blackout-royale.apk > ../build/export.log 2>&1 || true
grep -qiE "BUILD FAILED|ERROR: Project export" ../build/export.log && { grep -iE "wrong|error" ../build/export.log | head; exit 1; }
echo "built $(ls -la ../build/blackout-royale.apk | awk '{print $5}') bytes"
if [ "$1" = "install" ]; then $SDK/platform-tools/adb install -r ../build/blackout-royale.apk | tail -1; fi
