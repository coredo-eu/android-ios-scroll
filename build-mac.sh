#!/bin/zsh
# Build Scroll Helper on macOS with a locally installed Android SDK (no downloads).
# Env: ANDROID_HOME (default ~/Library/Android/sdk), BUILD_TOOLS (default 37.0.0),
#      PLATFORM (default android-37.1), KEYSTORE, KS_ALIAS, KS_PASS (apksigner --ks-pass format,
#      e.g. "env:MY_PW"). Without KEYSTORE a debug keystore is generated.
# Usage: ./build-mac.sh [install]
set -e
SDK=${ANDROID_HOME:-$HOME/Library/Android/sdk}
BT=$SDK/build-tools/${BUILD_TOOLS:-37.0.0}
JAR=$SDK/platforms/${PLATFORM:-android-37.1}/android.jar
ROOT=${0:A:h}
B=$ROOT/build
rm -rf $B && mkdir -p $B/gen $B/classes

$BT/aapt2 compile --dir $ROOT/res -o $B/res.zip
$BT/aapt2 link -I $JAR --manifest $ROOT/AndroidManifest.xml --java $B/gen --auto-add-overlay -o $B/unsigned.apk $B/res.zip
javac --release 11 -Xlint:-options -cp $JAR -d $B/classes \
  $B/gen/dev/satin/scrollhelper/R.java $ROOT/src/dev/satin/scrollhelper/*.java
$BT/d8 --min-api 29 --lib $JAR --output $B $B/classes/dev/satin/scrollhelper/*.class
(cd $B && zip -q unsigned.apk classes.dex)
$BT/zipalign -f -p 4 $B/unsigned.apk $B/aligned.apk

VER=$(sed -nE 's/.*android:versionName="([^"]+)".*/\1/p' $ROOT/AndroidManifest.xml)
OUT=$ROOT/scroll-helper-$VER.apk
if [[ -z "$KEYSTORE" ]]; then
  KEYSTORE=$ROOT/debug.keystore KS_ALIAS=androiddebugkey KS_PASS=pass:android
  [[ -f $KEYSTORE ]] || keytool -genkeypair -keystore $KEYSTORE -alias $KS_ALIAS -storepass android -keypass android \
    -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" >/dev/null
fi
$BT/apksigner sign --ks $KEYSTORE --ks-key-alias $KS_ALIAS --ks-pass $KS_PASS --out $OUT $B/aligned.apk
echo "built: $OUT"
[[ "$1" == "install" ]] && adb install -r $OUT
